import MrReviewAPI
import SFSafeSymbols
import SwiftUI

/// Keep geometry in source units. A fold or a different text width must not
/// move all the stops that follow it.
struct ReviewMap<Target: Hashable> {
    struct Stop: Identifiable {
        let id: Target
        let title: String
        let group: String
        let weight: Int
    }

    let stops: [Stop]
    let starts: [Double]

    init(_ stops: [Stop]) {
        self.stops = stops
        var total = 0.0
        let offsets = stops.map { stop in
            defer { total += Double(max(1, stop.weight)) }
            return total
        }
        starts = offsets.map { $0 / total } + [1]
    }

    func location(_ index: Int, fraction: Double) -> Double {
        guard stops.indices.contains(index) else { return 0 }
        return starts[index] + (starts[index + 1] - starts[index]) * min(1, max(0, fraction))
    }

    func index(_ x: Double) -> Int? {
        guard !stops.isEmpty else { return nil }
        var lo = 0, hi = stops.count
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if starts[mid] <= x {
                lo = mid
            } else {
                hi = mid
            }
        }
        return lo
    }

    func candidates(_ x: Double, width: Double) -> [Int] {
        guard width > 0, let first = index(x - 0.5 / width),
              let last = index(x + 0.5 / width) else { return [] }
        return Array(first ... last)
    }
}

struct ReviewStrip<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let index: Int
    let fraction: Double
    var detail: String?
    let jump: (Target) -> Void
    @Environment(\.reviewStyle) private var style
    @Environment(\.reviewProgress) private var progress
    @Environment(\.localProgress) private var localProgress
    private var states: [String: ProgressFile] {
        Dictionary(uniqueKeysWithValues: (progress?.files ?? []).map { ($0.id, $0) })
    }

    @Environment(\.changeMovement) private var movement
    @Environment(\.threadCommands) private var threads
    @GestureState private var preview: Int?
    @State private var choices: [Int] = []
    @State private var choosing = false

    var body: some View {
        if map.stops.indices.contains(index) {
            let states = states
            VStack(spacing: 0) {
                HStack {
                    Menu {
                        if let threads {
                            Section("Discussion") { ThreadButtons(commands: threads) }
                        }
                        ForEach(map.stops) { stop in
                            Button([
                                stop.title,
                                localProgress?.status(stop.group) ?? states[stop.group]?
                                    .statusLabel,
                            ].compactMap(\.self)
                                .joined(separator: " · ")) { jump(stop.id) }
                        }
                    } label: {
                        Text(verbatim: title).lineLimit(2).truncationMode(.middle)
                    }.accessibilityLabel("Jump in review").accessibilityValue(title)
                    Spacer()
                    if map.stops.count > 1 || movement?.previous != nil || movement?.next != nil {
                        Button { step(-1) } label: {
                            Label("Previous", systemSymbol: .chevronUp).frame(
                                minWidth: 44,
                                minHeight: 44,
                            ).contentShape(Rectangle())
                        }
                        .disabled(!canStep(-1))
                        Button { step(1) } label: { Label("Next", systemSymbol: .chevronDown).frame(
                            minWidth: 44,
                            minHeight: 44,
                        ).contentShape(Rectangle()) }
                            .disabled(!canStep(1))
                    }
                }
                .font(.subheadline)
                .labelStyle(.iconOnly)
                if let progress {
                    Text(localProgress?.counts ?? progress.counts).font(.caption)
                        .foregroundStyle(.secondary)
                }
                track
            }
            .padding(.horizontal, style.reader.inset)
            .confirmationDialog("Choose a destination", isPresented: $choosing) {
                ForEach(choices.filter(map.stops.indices.contains), id: \.self) { i in
                    Button(map.stops[i].title) { jump(map.stops[i].id) }
                }
            }
        }
    }

    private var title: String {
        if let preview, map.stops.indices.contains(preview) {
            return map.stops[preview].title
        }
        return [map.stops[index].title, detail].compactMap(\.self).joined(separator: " · ")
    }

    private func canStep(_ delta: Int) -> Bool {
        if let movement {
            return delta > 0 ? movement.next != nil : movement.previous != nil
        }
        return map.stops.indices.contains(index + delta)
    }

    private func step(_ delta: Int) {
        if let movement {
            (delta > 0 ? movement.next : movement.previous)?()
            return
        }
        if map.stops.indices.contains(index + delta) {
            jump(map.stops[index + delta].id)
        }
    }

    private var track: some View {
        let states = states
        return GeometryReader { area in
            Canvas { context, size in
                let height = style.diff.track
                let mid = size.height / 2
                for i in map.stops.indices {
                    let x = size.width * map.starts[i]
                    let gap: CGFloat = i == map.stops.count - 1 || map.stops[i + 1].group != map
                        .stops[i].group ? 3 : 1
                    let width = max(1, size.width * map.starts[i + 1] - x - gap)
                    let file = states[map.stops[i].group]
                    let fill: Color = switch file?.state {
                        case .reviewed, .acknowledged: .green.opacity(0.7)
                        case .skipped: .orange.opacity(0.75)
                        default: states.isEmpty && i == index ? .accentColor
                        .opacity(0.55) : .secondary.opacity(0.45)
                    }
                    context.fill(
                        Path(
                            roundedRect: CGRect(
                                x: x,
                                y: mid - height / 2,
                                width: width,
                                height: height,
                            ),
                            cornerRadius: 1,
                        ),
                        with: .color(fill),
                    )
                    if let file, width >= 10 {
                        let symbol = localProgress?
                            .symbol(file.id) ??
                            (file.state == .remaining ? (file.changed ? "◆" : "") : file
                                .state == .skipped ? "╱" : "✓")
                        context.draw(
                            Text(verbatim: symbol).font(.caption.bold()),
                            at: CGPoint(x: x + width / 2, y: mid),
                        )
                    }
                }
                let x = min(
                    size.width - 2,
                    max(2, size.width * map.location(index, fraction: fraction)),
                )
                context.fill(
                    Path(CGRect(x: x - 2, y: mid - height, width: 4, height: height * 2)),
                    with: .color(style.diff.marker),
                )
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($preview) { value, state, _ in
                    state = map.index(value.location.x / max(1, area.size.width))
                }
                .onEnded { value in
                    guard abs(value.location.y - area.size.height / 2) < area.size.height,
                          (0 ... area.size.width).contains(value.location.x) else { return }
                    let hits = map.candidates(
                        value.location.x / area.size.width,
                        width: area.size.width,
                    )
                    if hits.count == 1, let i = hits.first {
                        jump(map.stops[i].id)
                    } else if hits.count > 1 {
                        choices = hits; choosing = true
                    }
                })
        }
        .frame(height: style.diff.touchHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading position")
        .accessibilityValue([
            title,
            localProgress?.status(map.stops[index].group) ?? states[map.stops[index].group]?
                .statusLabel,
            localProgress?.counts ?? progress?.counts,
        ]
        .compactMap(\.self).joined(separator: " · "))
        .accessibilityAdjustableAction { direction in step(direction == .increment ? 1 : -1) }
    }
}
