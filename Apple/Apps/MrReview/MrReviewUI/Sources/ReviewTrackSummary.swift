import MrReviewAPI

/// Progress and author intent are independent. A mixed bucket can contain a
/// pending decision, confirmed reviews, and a critical change at the same time.
struct ReviewTrackSummary: Equatable {
    private(set) var reviewed = 0
    private(set) var skipped = 0
    private(set) var waiting = 0
    private(set) var remaining = 0
    private(set) var focusCount = 0
    private(set) var critical = 0
    private(set) var issue = false
    private(set) var changed = false

    init(
        map: ReviewMap<some Hashable>,
        range: Range<Int>,
        local: LocalProgress?,
        markers: [String: ReviewTrackMarker],
    ) {
        for i in range.clamped(to: map.fileOffset ..< map.stops.count) {
            let id = map.stops[i].group
            let row = local?.file(id)
            let pending = local?.waiting(id) == true
            let state = pending ? nil : row?.state
            if pending {
                waiting += 1
            } else if state == .reviewed || state == .acknowledged {
                reviewed += 1
            } else if state == .skipped {
                skipped += 1
            } else {
                remaining += 1
                if row?.changed == true {
                    changed = true
                }
            }
            if local?.needsAttention(id) == true {
                issue = true
            }
            // The map points to work left to inspect. The full tree and
            // rail keep the file's markers even after it has been reviewed.
            if pending || state == nil || state == .remaining, let marker = markers[id] {
                focusCount += marker.focusCount
                if marker.critical {
                    critical += 1
                }
            }
        }
    }

    var progress: String {
        var labels = ["\(reviewed) reviewed"]
        if skipped > 0 {
            labels.append("\(skipped) skipped")
        }
        if waiting > 0 {
            labels.append("\(waiting) awaiting confirmation")
        }
        labels.append("\(remaining) left")
        return labels.joined(separator: " · ")
    }

    var attention: String? {
        var labels = [String]()
        if issue {
            labels.append("Check decision")
        }
        if changed {
            labels.append("Changed")
        }
        if critical > 0 {
            labels.append("\(critical) critical")
        }
        if focusCount > 0 {
            let areas = focusCount == 1 ? "1 focus area" : "\(focusCount) focus areas"
            labels.append(areas)
        }
        return labels.isEmpty ? nil : labels.joined(separator: " · ")
    }
}
