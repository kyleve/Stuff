import MrReviewAPI
import SFSafeSymbols
import SwiftUI

/// Only realized rows ask for local progress and rename details. Both navigator
/// widths and the inspector use the same description of each row.
struct PullFileItem {
    let row: PullFileTree.Row
    let title: String
    let path: String
    let note: String?
    let progress: String?
    let status: SFSymbol?
    let unavailable: Bool

    @MainActor
    init(_ row: PullFileTree.Row, reader: PullReader, local: LocalProgress?) {
        self.row = row
        if let file = row.file {
            title = reader.archiveName(file) ?? SidebarFileNames.name(file.path)
            path = file.path
            let revision = reader.historyFiles[file.id]?.title
            let renamed = file.old.flatMap { $0.path == file.path ? nil : "From " + $0.path }
            let notes = [revision, renamed].compactMap(\.self)
            note = notes.isEmpty ? nil : notes.joined(separator: " · ")
            let id = file.id
            unavailable = reader.usingRules && reader.section(id)?.ruleFailure != nil
            progress = local?.status(id)
            if unavailable || local?.needsAttention(id) == true {
                status = .exclamationmarkTriangle
            } else if local?.waiting(id) == true {
                status = .clock
            } else {
                switch local?.file(id)?.state {
                    case .reviewed, .acknowledged: status = .checkmarkCircle
                    case .skipped: status = .forward
                    case .remaining, nil: status = reader.isSettings(id) ? .gearshape : nil
                }
            }
        } else {
            title = row.folder?.name ?? ""
            path = row.folder?.path ?? ""
            note = nil
            unavailable = false
            status = nil
            progress = nil
        }
    }

    var level: String? {
        if unavailable {
            return "Rules unavailable"
        }
        if row.critical {
            return row.folder == nil ? "Critical" : "\(row.criticalCount) critical"
        }
        if status == .gearshape {
            return "Review settings"
        }
        if row.level == .regular {
            return nil
        }
        return row.level?.rawValue.capitalized
    }

    var symbol: SFSymbol {
        if let status {
            return status
        }
        switch row.level {
            case .critical: return .diamond
            case .skim: return .eye
            case .unimportant: return .rectangleCompressVertical
            case .regular, nil: return row.file?.isImage == true ? .photo : .docText
        }
    }

    var focus: String? {
        switch row.focusCount {
            case 0: nil
            case 1: "1 focus area"
            default: row.focusCount.formatted() + " focus areas"
        }
    }

    var changes: String {
        guard let file = row.file else {
            return row.count == 1 ? "1 file" : row.count.formatted() + " files"
        }
        guard let added = file.additions, let deleted = file.deletions else {
            return file.isImage ? "Image" : "Binary"
        }
        return added.formatted() + " added, " + deleted.formatted() + " deleted"
    }

    var summary: String {
        let expanded = row.folder == nil ? nil : (row.expanded ? "Expanded" : "Collapsed")
        return [expanded, changes, level, focus, progress, note].compactMap(\.self)
            .joined(separator: " · ")
    }
}

struct FileChanges: View {
    let item: PullFileItem
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if let file = item.row.file, let plus = file.additions, let minus = file.deletions {
            HStack(spacing: style.files.tree.gap) {
                Text(verbatim: "+" + plus.formatted()).foregroundStyle(style.diff.plus)
                    .frame(minWidth: style.files.numberWidth, alignment: .trailing)
                Text(verbatim: "−" + minus.formatted()).foregroundStyle(style.diff.minus)
                    .frame(minWidth: style.files.numberWidth, alignment: .trailing)
            }
        } else {
            Text(verbatim: item.changes).foregroundStyle(style.deck.muted)
        }
    }
}

struct FileCriticalMark: View {
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Image(systemSymbol: .diamond)
            .overlay { Image(systemSymbol: .exclamationmark).font(style.files.criticalMark) }
            .foregroundStyle(style.files.critical)
    }
}
