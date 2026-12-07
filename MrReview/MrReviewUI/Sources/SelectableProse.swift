import SwiftUI
import UIKit

struct SelectableProse: UIViewRepresentable {
    let source: String
    @Environment(\.reviewStyle) private var style
    @Environment(\.passageDiscussion) private var passage
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UITextView {
        let view = PassageTextView()
        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.tapped(_:)),
        )
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        view.isEditable = false
        view.isScrollEnabled = false
        view.isSelectable = true
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.linkTextAttributes = [
            .foregroundColor: UIColor.link,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ]
        view.delegate = context.coordinator
        return view
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: UITextView,
        context _: Context,
    ) -> CGSize? {
        guard let width = proposal.width, width.isFinite else { return nil }
        return uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.open = openURL
        context.coordinator.passage = passage
        view.accessibilityCustomActions = passage?.reader.summary != nil ? [
            UIAccessibilityCustomAction(name: "Comment on selection") { [weak view] _ in
                (view as? PassageTextView)?.startComment() ?? false
            },
            UIAccessibilityCustomAction(name: "Add guidance to selection") { [weak view] _ in
                (view as? PassageTextView)?.startComment(guidance: true) ?? false
            },
        ] : nil
        let traits = UITraitCollection(preferredContentSizeCategory: context.environment
            .sizeCategory.uiCategory)
        context.coordinator.apply(
            source,
            to: view,
            font: UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits),
            style: style,
        )
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var open: OpenURLAction?
        var passage: PassageDiscussion?
        private struct Highlight {
            let mark: DiscussionMark
            let range: NSRange
        }

        private var highlights: [Highlight] = []
        private var marks: [DiscussionMark] = []
        private var selected: DiscussionItem?
        private var links: [Int: URL] = [:]
        private var mapping: ProseMapping?
        private var font: UIFont?
        private var style: MrReviewStylesheet?

        func apply(_ source: String, to view: UITextView, font: UIFont, style: MrReviewStylesheet) {
            let currentMarks = passage?.marks ?? []
            let active = passage?.reader.selected
            guard source != mapping?.source || self.font != font || self.style != style ||
                currentMarks != marks || selected != active
            else { return }
            let selection = mapping?.source == source ? view.selectedRange : nil
            let mapping = ProseMapping(source)
            self.mapping = mapping
            marks = currentMarks
            selected = active
            self.font = font
            self.style = style
            let value = NSMutableAttributedString(string: String(mapping.text.characters))
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = style.reader.paragraphSpacing
            links.removeAll()
            for run in mapping.text.runs {
                let range = NSRange(run.range, in: mapping.text)
                let intent = run.inlinePresentationIntent ?? []
                var descriptor = font.fontDescriptor
                var traits = descriptor.symbolicTraits
                if intent.contains(.stronglyEmphasized) {
                    traits.insert(.traitBold)
                }
                if intent.contains(.emphasized) {
                    traits.insert(.traitItalic)
                }
                if intent
                    .contains(.code)
                {
                    descriptor = descriptor.withDesign(.monospaced) ?? descriptor
                }
                let face = UIFont(
                    descriptor: descriptor.withSymbolicTraits(traits) ?? descriptor,
                    size: font.pointSize,
                )
                value.addAttributes(
                    [.font: face, .foregroundColor: UIColor.label, .paragraphStyle: paragraph],
                    range: range,
                )
                // Give TextKit an absolute inert URL. Relative Markdown links
                // can otherwise disappear or resolve against the host bundle.
                if let link = run.link,
                   let placeholder = URL(string: "mrreview-link://passage/\(range.location)")
                {
                    links[range.location] = link
                    value.addAttribute(.link, value: placeholder, range: range)
                }
                if intent.contains(.strikethrough) {
                    value.addAttribute(
                        .strikethroughStyle,
                        value: NSUnderlineStyle.single.rawValue,
                        range: range,
                    )
                }
            }
            highlights = marks.compactMap { mark in
                guard let selection = mark.selection,
                      let range = mapping.displayedRange(for: selection) else { return nil }
                return Highlight(mark: mark, range: range)
            }
            for active in [false, true] {
                for highlight in highlights where (highlight.mark.id == selected) == active {
                    let fill = active ? style.discussion.selectedFill : style.discussion.fill
                    value.addAttribute(
                        .backgroundColor,
                        value: UIColor(fill),
                        range: highlight.range,
                    )
                    if active {
                        value.addAttribute(
                            .underlineStyle,
                            value: NSUnderlineStyle.double.rawValue,
                            range: highlight.range,
                        )
                    }
                }
            }
            view.attributedText = value
            if let selection, selection.location != NSNotFound {
                view.selectedRange = selection
            }
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? UITextView, view.selectedRange.length == 0,
                  let range = view.characterRange(at: gesture.location(in: view)) else { return }
            let index = view.offset(from: view.beginningOfDocument, to: range.start)
            guard index >= 0, index < view.attributedText.length,
                  view.attributedText.attribute(.link, at: index, effectiveRange: nil) == nil
            else { return }
            let matching = highlights.filter { $0.range.contains(index) }.map(\.mark)
            if !matching.isEmpty {
                passage?.reader.openMarks(matching)
            }
        }

        func choose(_ range: NSRange, guidance: Bool) -> Bool {
            guard let passage, passage.reader.summary != nil,
                  let selection = mapping?.selection(range) else { return false }
            passage.reader.choose(passage.target, selection: selection, guidance: guidance)
            return true
        }

        func textView(
            _: UITextView,
            editMenuForTextIn range: NSRange,
            suggestedActions: [UIMenuElement],
        ) -> UIMenu? {
            guard let passage, passage.reader.summary != nil,
                  let selection = mapping?.selection(range) else { return nil }
            let picking = passage.reader.picking
            var actions = [UIAction(title: picking ? "Attach here" : "Comment") { _ in
                passage.reader.choose(passage.target, selection: selection, guidance: false)
            }]
            if !picking {
                actions.append(UIAction(title: "Add guidance") { _ in
                    passage.reader.choose(passage.target, selection: selection, guidance: true)
                })
            }
            return UIMenu(children: actions + suggestedActions)
        }

        func textView(
            _: UITextView,
            primaryActionFor textItem: UITextItem,
            defaultAction _: UIAction,
        ) -> UIAction? {
            guard case .link = textItem.content,
                  let url = links[textItem.range.location] else { return nil }
            return UIAction { [weak self] _ in self?.open?(url) }
        }

        /// Suppress system link previews and actions that could load external
        /// Markdown targets outside the authorized document resolver.
        func textView(
            _: UITextView,
            menuConfigurationFor _: UITextItem,
            defaultMenu _: UIMenu,
        ) -> UITextItem.MenuConfiguration? {
            nil
        }
    }
}

private final class PassageTextView: UITextView {
    override var keyCommands: [UIKeyCommand]? {
        guard selectedRange.length > 0,
              (delegate as? SelectableProse.Coordinator)?.passage?.reader.summary != nil
        else {
            return super.keyCommands
        }
        let comment = UIKeyCommand(
            input: "m",
            modifierFlags: [.command, .alternate],
            action: #selector(commentOnSelection),
        )
        comment.discoverabilityTitle = "Comment on selection"
        return [comment] + (super.keyCommands ?? [])
    }

    @objc private func commentOnSelection() {
        _ = startComment()
    }

    func startComment(guidance: Bool = false) -> Bool {
        (delegate as? SelectableProse.Coordinator)?
            .choose(selectedRange, guidance: guidance) ?? false
    }
}

extension ContentSizeCategory {
    fileprivate var uiCategory: UIContentSizeCategory {
        switch self {
            case .extraSmall: .extraSmall
            case .small: .small
            case .medium: .medium
            case .large: .large
            case .extraLarge: .extraLarge
            case .extraExtraLarge: .extraExtraLarge
            case .extraExtraExtraLarge: .extraExtraExtraLarge
            case .accessibilityMedium: .accessibilityMedium
            case .accessibilityLarge: .accessibilityLarge
            case .accessibilityExtraLarge: .accessibilityExtraLarge
            case .accessibilityExtraExtraLarge: .accessibilityExtraExtraLarge
            case .accessibilityExtraExtraExtraLarge: .accessibilityExtraExtraExtraLarge
            @unknown default: .large
        }
    }
}
