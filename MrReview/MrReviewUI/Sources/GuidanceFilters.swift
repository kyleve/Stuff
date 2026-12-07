import MrReviewAPI
import SwiftUI

struct GuidanceFilter {
    enum State: String, CaseIterable {
        case proposed = "Proposed"
        case active = "In force"
        case inactive = "Inactive"
        case detached = "Needs placement"
    }

    var page: String?
    var author: String?
    var kind: GuidanceKind?
    var state: State?

    func matches(_ note: GuidanceNote) -> Bool {
        switch state {
            case .proposed where note.proposal == nil: return false
            case .active where note.effective == nil: return false
            case .inactive where note.proposal != nil || note.effective != nil: return false
            case .detached where note.anchor == nil || note.placement != nil: return false
            default: break
        }
        let current = [note.proposal, note.effective].compactMap(\.self)
        let versions = current.isEmpty ? [note.latestWording].compactMap(\.self) : current
        return versions.contains { event in
            guard let wording = event.guidance,
                  author == nil || author == event.actor.label,
                  kind == nil || kind == wording.kind else { return false }
            guard let page else { return true }
            switch wording.scope {
                case .series: return true
                case let .page(path): return page == path
                case .target: return page == (note.placement ?? note.anchor)?.page
            }
        }
    }
}

struct GuidanceFilters: View {
    @Binding var filter: GuidanceFilter
    let pages: [ReviewDocument]
    let authors: [String]

    var body: some View {
        Picker("Applies to", selection: $filter.page) {
            Text("Any page").tag(String?.none)
            ForEach(pages) { Text($0.path).tag(Optional($0.path)) }
        }
        Picker("Kind", selection: $filter.kind) {
            Text("Any kind").tag(GuidanceKind?.none)
            ForEach([GuidanceKind.hint, .preference, .requirement], id: \.self) {
                Text($0.rawValue.capitalized).tag(Optional($0))
            }
        }
        Picker("Author", selection: $filter.author) {
            Text("Anyone").tag(String?.none)
            ForEach(authors, id: \.self) { Text($0).tag(Optional($0)) }
        }
        Picker("State", selection: $filter.state) {
            Text("Any state").tag(GuidanceFilter.State?.none)
            ForEach(GuidanceFilter.State.allCases, id: \.self) {
                Text($0.rawValue).tag(Optional($0))
            }
        }
        Button("Clear filters") { filter = GuidanceFilter() }
    }
}
