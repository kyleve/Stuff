import SwiftUI
import UIKit

/// UIKit reports logical UTF-16 offsets, independent of line wrapping. Keep
/// Markdown run positions so a selection can be traced back through emphasis
/// and links. Decline transformed runs rather than guessing an exact range.
struct ProseMapping {
    let source: String
    let text: AttributedString

    init(_ source: String) {
        self.source = source
        text = inlineMarkdown(source)
    }

    func sourceRanges(for selection: NSRange) -> [NSRange]? {
        guard selection.location != NSNotFound, selection.length > 0,
              Range(selection, in: String(text.characters)) != nil else { return nil }
        var result: [NSRange] = []
        for run in text.runs {
            let displayed = NSRange(run.range, in: text)
            let overlap = NSIntersectionRange(displayed, selection)
            guard overlap.length > 0 else { continue }
            // Foundation can report just the first scalar for a source run.
            // Its start is exact. Validate the entire visible run against the
            // original before using its UTF-16 length to map a partial selection.
            guard let position = run.markdownSourcePosition, let start = NSRange(
                position,
                in: source,
            )?.location else { return nil }
            let original = NSRange(location: start, length: displayed.length)
            guard let range = Range(original, in: source),
                  source[range] == String(text[run.range].characters) else { return nil }
            result.append(NSRange(
                location: original.location + overlap.location - displayed.location,
                length: overlap.length,
            ))
        }
        return result
    }
}

struct SelectableProse: UIViewRepresentable {
    let source: String
    @Environment(\.reviewStyle) private var style
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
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
        private var links: [Int: URL] = [:]
        private var mapping: ProseMapping?
        private var font: UIFont?
        private var style: MrReviewStylesheet?

        func apply(_ source: String, to view: UITextView, font: UIFont, style: MrReviewStylesheet) {
            guard source != mapping?.source || self.font != font || self.style != style
            else { return }
            let selection = mapping?.source == source ? view.selectedRange : nil
            let mapping = ProseMapping(source)
            self.mapping = mapping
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
            view.attributedText = value
            if let selection, selection.location != NSNotFound {
                view.selectedRange = selection
            }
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
