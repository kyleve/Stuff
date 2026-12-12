import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileNotes: View {
    let reader: PullReader
    let file: PullFile
    @Environment(\.reviewStyle) private var style

    @Environment(\.localProgress) private var local

    private var detail: String {
        let names = [
            "M": "Modified",
            "A": "Added",
            "D": "Deleted",
            "R": "Renamed",
            "C": "Copied",
            "T": "Type changed",
        ]
        let mode = [file.old?.mode, file.new?.mode].compactMap(\.self)
        var values = [String]()
        if file.status != "M" || file.old?.mode != file.new?.mode {
            values.append(names[file.status] ?? file.status)
        }
        if file.old?.mode != file.new?.mode {
            values.append(mode.joined(separator: " → "))
        }
        if let old = file.old, old.path != file.path {
            values.append("From \(old.path)")
        }
        return values.joined(separator: " · ")
    }

    var body: some View {
        if !detail.isEmpty {
            Text(verbatim: detail).foregroundStyle(.secondary)
        }
        if file.old?.mode == "160000" || file.new?.mode == "160000" {
            Text([file.old?.oid, file.new?.oid].compactMap(\.self).joined(separator: " → "))
                .textSelection(.enabled)
        }
        let hidden = reader.isHidden(file.id)
        ForEach((reader.focus[file.id] ?? []).filter {
            $0.issue == nil && ($0.lines == nil || hidden || reader.readsDocument(file.id))
        }, id: \.self) { mark in
            Label(mark.reason, systemSymbol: .scope).foregroundStyle(style.mark.tint)
        }
        if let item = local?.file(file.id),
           let message = item.issue ?? item.reason
        {
            Text(verbatim: message)
        }
        if hidden,
           let issue = reader.section(file.id)?.issue ?? reader.section(file.id)?.patch?.issue
        {
            Label(issue, systemSymbol: .exclamationmarkTriangle)
        }
        PullRuleNotes(reader: reader, file: file)
    }
}
