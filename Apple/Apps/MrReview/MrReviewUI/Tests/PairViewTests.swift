import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PairViewTests {
    @Test func pastedAddressAndCodeKeepLeadingZeroesAndRequireAnExactDestination() {
        var draft = PairDraft(.mac, address: "  mini.example.ts.net\n", code: "001234\n")
        draft.device = "  Work laptop "
        #expect(draft.server?.endpoint.absoluteString == "https://mini.example.ts.net")
        #expect(draft.request.deviceName == "Work laptop")
        #expect(draft.request.code == "001234")
        #expect(draft.request.isValid)
        draft.code = "0012345"
        #expect(!draft.request.isValid)
        draft.address = "https://mini.example.ts.net/other"
        #expect(draft.server == nil)
        draft.address = "https://127.0.0.1:4443#" + String(repeating: "ab", count: 32)
        #expect(draft.server?.fingerprint == String(repeating: "ab", count: 32))
    }

    @Test func localAddressHasRoomToReadTheFingerprint() throws {
        let address = "https://127.0.0.1:4443#" + String(repeating: "ab", count: 32)
        let host = UIHostingController(rootView: PairView(
            connection: .unpaired,
            changingPairing: false,
            inspect: nil,
            pendingLink: false,
            initial: PairDraft(.phone, address: address),
        ) { _, _ in }.reviewRoot())
        try show(host) { _ in
            func editor(_ view: UIView) -> UITextView? {
                if let text = view as? UITextView, text.isEditable,
                   text.text == address
                {
                    return text
                }
                return view.subviews.lazy.compactMap(editor).first
            }
            host.view.frame.size = CGSize(width: 370, height: 820)
            host.view.layoutIfNeeded()
            try waitFor {
                guard let text = editor(host.view), text.bounds.width > 0 else { return false }
                let needed = text.sizeThatFits(CGSize(
                    width: text.bounds.width,
                    height: .greatestFiniteMagnitude,
                ))
                return text.bounds.height > 0 && text.bounds.height + 1 >= needed.height
            }
        }
    }

    @Test func resizingKeepsOneSecureCodeFieldAndDoesNotSubmit() throws {
        var submissions = 0
        let host = UIHostingController(rootView: PairView(
            connection: .unpaired,
            changingPairing: false,
            inspect: nil,
            pendingLink: true,
            initial: PairDraft(.phone, address: "mini.example.ts.net"),
        ) { _, _ in submissions += 1 }.reviewRoot())
        try show(host) { _ in
            func fields(_ view: UIView) -> [UITextField] {
                if let field = view as? UITextField, field.isSecureTextEntry {
                    return [field]
                }
                return view.subviews.flatMap(fields)
            }
            host.view.frame.size = CGSize(width: 370, height: 820)
            host.view.layoutIfNeeded()
            try waitFor { fields(host.view).count == 1 }
            let field = try #require(fields(host.view).first)
            #expect(field.textContentType == .oneTimeCode)
            #expect(field.becomeFirstResponder())
            field.insertText("001234")
            try waitFor { field.text == "001234" }
            let start = field.convert(field.bounds, to: host.view).midX
            host.view.frame.size = CGSize(width: 920, height: 680)
            host.view.layoutIfNeeded()
            try waitFor { field.convert(field.bounds, to: host.view).midX > start + 150 }
            #expect(fields(host.view) == [field])
            #expect(field.isFirstResponder)
            #expect(field.text == "001234")
            #expect(submissions == 0)
            field.resignFirstResponder()
        }
    }
}
