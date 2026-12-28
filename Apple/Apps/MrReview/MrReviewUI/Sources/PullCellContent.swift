import BroadwayCore
import BroadwayUI
import MrReviewAPI
import SwiftUI

/// UIKit reuses a cell for different source coordinates. Keep disclosure,
/// selection and presentation state attached to the original row.
struct PullCellContent: View {
    let reader: PullReader
    let entry: PullReader.Entry?
    let image: @MainActor (String, PullSide) async throws -> Data

    var body: some View {
        // Plain lines account for almost every cell on a long scroll. They
        // already supply their own font, width, alignment and accessibility.
        if case let .line(row) = entry?.kind, row.omission == nil {
            PullCodeRow(reader: reader, row: row).id(row.id)
        } else {
            detail
        }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let entry {
                switch entry.kind {
                    case .header:
                        PullFileHeader(reader: reader, file: entry.file)
                        if let code = reader.code, !reader.isHidden(entry.file.id) {
                            InlineComments(
                                reader: reader,
                                code: code,
                                marks: code.marks[header: entry.file.id],
                            )
                        }
                    case .archiveHistory:
                        PullHistoryDisclosure(reader: reader).padding()
                    case .documentStatus:
                        if let section = reader.section(entry.file.id) {
                            PullDocumentStatus(reader: reader, section: section)
                        }
                    case let .block(block):
                        if let section = reader.section(entry.file.id) {
                            PullDocumentBlock(reader: reader, section: section, block: block)
                            if let code = reader.code {
                                InlineComments(
                                    reader: reader,
                                    code: code,
                                    marks: code.marks(in: block, section: section),
                                )
                            }
                        }
                    case .image:
                        SnapshotComparison(reader: reader, file: entry.file) { try await image(
                            entry.file.id,
                            $0,
                        ) }
                        .padding()
                    case .status:
                        PullPatchStatus(reader: reader, file: entry.file)
                    case let .line(row):
                        if row.omission != nil {
                            PullGap(reader: reader, row: row)
                        }
                        if row.omitted == 0 {
                            PullCodeRow(reader: reader, row: row)
                        }
                }
            } else {
                PullHeader(reader: reader)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(ReviewFont.body)
        .id(entry?.id ?? PullPosition(file: ""))
    }
}

/// Refresh an already visible hosting configuration when its SwiftUI
/// environment changes. Scrolling to another line leaves these values alone.
@MainActor
struct PullCellAppearance: Equatable {
    let broadway: BContext
    let size: DynamicTypeSize
    let direction: LayoutDirection
    let scheme: ColorScheme
    let locale: Locale
    let progress: ObjectIdentifier?
    let commands: ObjectIdentifier?
    let library: ObjectIdentifier?
    let shelf: ObjectIdentifier?
    let syntax: UUID?

    init(_ environment: EnvironmentValues) {
        broadway = environment.bContext
        size = environment.dynamicTypeSize
        direction = environment.layoutDirection
        scheme = environment.colorScheme
        locale = environment.locale
        progress = environment.localProgress.map(ObjectIdentifier.init)
        commands = environment.progressCommands.map { ObjectIdentifier($0.model) }
        library = environment.libraryNavigation.map(ObjectIdentifier.init)
        shelf = environment.reviewShelf.map(ObjectIdentifier.init)
        syntax = environment.reviewSyntax?.generation
    }
}
