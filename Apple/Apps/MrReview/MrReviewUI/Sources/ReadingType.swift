import BroadwayCore
import SwiftUI
import UIKit

extension MrReviewStylesheet.Reader {
    /// One resolved scale for SwiftUI blocks and the selectable TextKit bridge.
    /// A size choice multiplies the user's Dynamic Type scale only in the document.
    struct ReadingType: Equatable {
        let pointSize: CGFloat
        let code: Font
        let title: Font
        let reviewTitle: Font
        let heading: Font
        let subheading: Font
        let blockSpacing: CGFloat
        let headingInset: CGFloat

        init(size: ReadingSize = .standard, category: BContentSizeCategory = .large) {
            func points(_ value: CGFloat, _ role: UIFont.TextStyle) -> CGFloat {
                BScaledDimension.value(value * size.scale, relativeTo: role, category: category)
            }
            pointSize = points(16, .body)
            code = Font.callout.monospaced().scaled(by: 12.0 / 16.0 * size.scale)
            title = .system(size: points(30, .largeTitle), weight: .bold, design: .serif)
            reviewTitle = .system(size: points(25, .title1), weight: .bold, design: .serif)
            heading = .system(size: points(22, .title2), weight: .semibold, design: .serif)
            subheading = .system(size: points(19, .headline), weight: .semibold, design: .serif)
            blockSpacing = points(15, .body)
            headingInset = points(14, .body)
        }

        func heading(level: Int) -> Font {
            switch level {
                case 1: title
                case 2: heading
                default: subheading
            }
        }

        var body: Font {
            .system(size: pointSize, design: .serif)
        }

        var prose: UIFont {
            let base = UIFont.systemFont(ofSize: pointSize).fontDescriptor
            return UIFont(descriptor: base.withDesign(.serif) ?? base, size: pointSize)
        }

        /// Zooming the type changes the amount of text on a line, not the column.
        let width: CGFloat = 600

        /// TextKit and SwiftUI both add this space to the font's natural line height.
        var lineSpacing: CGFloat {
            max(0, pointSize * 1.75 - prose.lineHeight)
        }
    }
}
