import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct RevisionLabel: View {
    let model: ReviewDetailModel
    let display: DisplayedReview

    var body: some View {
        Button { model.versionsOpen = true } label: {
            VStack {
                if display.showingChanges, let earlier = display.earlier {
                    Text("\(earlier.title) → \(display.title)").bold()
                        .accessibilityLabel("Changes from \(earlier.title) to \(display.title)")
                    if model.timeline.siblings(of: earlier)
                        .contains(where: { $0.id == display.revision?.id })
                    {
                        Text("Sibling revisions · View change notes").font(ReviewFont.caption)
                    } else {
                        Text("View both versions and their change notes").font(ReviewFont.caption)
                    }
                } else {
                    Text(display.title).bold()
                    if let revision = display.revision,
                       !model.timeline.siblings(of: revision).isEmpty
                    {
                        Text("Sibling revision").font(ReviewFont.caption)
                    }
                    if display.revision == nil, !model.timeline.incomplete, !model.timeline.forked,
                       let latest = model.timeline.tips.first,
                       latest.digest == display.reader.content.digest
                    {
                        Text("Identical to \(latest.title)").font(ReviewFont.caption)
                    }
                }
            }
            .multilineTextAlignment(.center)
            .lineLimit(2)
        }
        .font(ReviewFont.subheadline)
    }
}

struct RevisionToolbar: ToolbarContent {
    let model: ReviewDetailModel
    let display: DisplayedReview
    let reviewID: String
    var association: PullAssociation?
    @Environment(\.reviewToasts) private var toasts

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("Versions and Change Notes", systemSymbol: .clock) {
                    model.versionsOpen = true
                }
                let previous = model.timeline.neighbor(of: display.revision?.id, direction: -1)
                let next = model.timeline.neighbor(of: display.revision?.id, direction: 1)
                Button(model.timeline.stepTitle(
                    from: display.revision,
                    to: previous,
                    fallback: "Previous Version",
                )) {
                    if let previous {
                        model.step(to: previous)
                    }
                }
                .keyboardShortcut(.leftArrow, modifiers: [.option, .command])
                .disabled(previous == nil)
                Button(model.timeline.stepTitle(
                    from: display.revision,
                    to: next,
                    fallback: "Next Version",
                )) {
                    if let next {
                        model.step(to: next)
                    }
                }
                .keyboardShortcut(.rightArrow, modifiers: [.option, .command])
                .disabled(next == nil)
                Button("Latest Draft") { model.choose(nil, refreshDraft: true) }
                Button(display.showingChanges ? "Hide Changes" : "Show Changes") {
                    model.toggleChanges()
                }
                .disabled(!display.showingChanges && model.timeline
                    .bases(for: display.revision?.id).isEmpty)
                Button("Copy Review Link", systemSymbol: .link) {
                    UIPasteboard.general.string = display.link(reviewID, association: association)
                        .absoluteString
                    toasts?.show("Review link copied")
                }
            } label: { Label("Review Versions", systemSymbol: .clock) }
                .disabled(model.loading)
        }
    }
}

struct RevisionList: View {
    let model: ReviewDetailModel
    let display: DisplayedReview
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if display.showingChanges, let earlier = display.earlier {
                    Section("From") { RevisionNotes(item: earlier) }
                    Section("To") {
                        if let revision = display.revision {
                            RevisionNotes(item: revision)
                        } else {
                            Text("Latest draft · Unrecorded changes have no saved explanation yet.")
                        }
                    }
                    Button("Hide Changes") { model.toggleChanges() }
                }
                if model.timeline.incomplete {
                    Text(
                        "Only verified versions are available. Choose an intact version or comparison explicitly.",
                    )
                } else if model.timeline.forked {
                    Text(
                        "This history has multiple tips. Choose a branch or compare versions explicitly until the branches are reconciled.",
                    )
                }
                Section("Read a version") {
                    ForEach(model.timeline.revisions) { revision in
                        VStack(alignment: .leading) {
                            Button { model.choose(revision.id) } label: {
                                if display.revision?.id == revision.id {
                                    Label(revision.title, systemSymbol: .checkmark)
                                } else {
                                    Text(revision.title)
                                }
                            }
                            .buttonStyle(.borderless)
                            Text(String(revision.id.prefix(8)))
                                .font(ReviewFont.caption.monospaced())
                            if model.timeline.forked,
                               model.timeline.tips.contains(where: { $0.id == revision.id })
                            {
                                Text("Branch tip").font(ReviewFont.caption.bold())
                            }
                            let siblings = model.timeline.siblings(of: revision)
                            if !siblings.isEmpty {
                                Text("Sibling of " + siblings.map(\.title).joined(separator: ", "))
                                    .font(ReviewFont.caption)
                            }
                            if !revision.parents.isEmpty {
                                Text("Follows " + revision.parents.map { id in
                                    model.timeline.revisions.first { $0.id == id }?
                                        .title ?? String(id.prefix(8))
                                }.joined(separator: ", ")).font(ReviewFont.caption)
                            }
                            RevisionNotes(item: revision, showsTitle: false)
                        }
                    }
                    Button("Latest Draft") { model.choose(nil, refreshDraft: true) }
                }
                let earlier = model.timeline.bases(for: display.revision?.id)
                if !earlier.isEmpty {
                    Section("Compare a version to \(display.title)") {
                        ForEach(earlier) { base in
                            Button(base.title + " · " + String(base.id.prefix(8))) { model.choose(
                                display.revision?.id,
                                comparing: base.id,
                            ) }
                        }
                    }
                }
            }
            .navigationTitle("Versions")
            .disabled(model.loading)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private struct RevisionNotes: View {
    let item: ReviewRevision
    var showsTitle = true

    var body: some View {
        VStack(alignment: .leading) {
            if showsTitle {
                Text(item.title).font(ReviewFont.headline)
            }
            Text("\(item.author) · \(item.created.formatted())").font(ReviewFont.caption)
                .foregroundStyle(.secondary)
            ReviewProse(source: item.explanation)
            if !item.changes.isEmpty {
                DisclosureGroup("Changed inputs (\(item.changes.count))") {
                    ForEach(item.changes, id: \.self) { change in
                        VStack(alignment: .leading) {
                            Text(verbatim: change.path).font(ReviewFont.body.monospaced())
                            let action = change.before == nil ? "Added" : change
                                .after == nil ? "Removed" : "Modified"
                            if item.parents.count > 1, let parent = change.parent {
                                Text("\(action) since \(parent.prefix(8))").font(ReviewFont.caption)
                            } else {
                                Text(action).font(ReviewFont.caption)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }
}
