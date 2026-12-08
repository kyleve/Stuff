import MrReviewAPI
import SwiftUI

struct PlanMap {
    struct Location {
        let index: Int
        let fraction: Double
    }

    let map: ReviewMap<Passage>
    private let locations: [Passage: Location]

    init(_ pages: [ReviewDocument]) {
        var stops: [ReviewMap<Passage>.Stop] = []
        var locations: [Passage: Location] = [:]
        for (pageIndex, page) in pages.enumerated() {
            var starts = page.blocks.indices.filter { page.blocks[$0].kind == .heading }
            if starts.first != 0 {
                starts.insert(0, at: 0)
            }
            for (section, first) in starts.enumerated() {
                let end = section + 1 < starts.count ? starts[section + 1] : page.blocks.endIndex
                let blocks = page.blocks[first ..< end]
                let heading = blocks.first?.kind == .heading ? blocks.first?.text ?? blocks.first?
                    .source : "Introduction"
                let target = Passage(page: page.id, block: blocks.first?.id)
                let total = blocks.reduce(0) { $0 + max(1, $1.source.utf8.count) }
                var offset = 0
                if section == 0 {
                    locations[Passage(page: page.id, block: nil)] = Location(
                        index: stops.count,
                        fraction: 0,
                    )
                }
                for block in blocks {
                    locations[Passage(page: page.id, block: block.id)] = Location(
                        index: stops.count,
                        fraction: Double(offset) / Double(total),
                    )
                    offset += max(1, block.source.utf8.count)
                }
                let pageLabel = pages.count > 1 ? "Page \(pageIndex + 1) of \(pages.count)" : "This page"
                let sectionLabel = starts
                    .count > 1 ? " · Section \(section + 1) of \(starts.count)" : ""
                let title = pageLabel + sectionLabel + " · " + (heading ?? page.title)
                stops.append(.init(id: target, title: title, group: page.id, weight: total))
            }
        }
        map = ReviewMap(stops)
        self.locations = locations
    }

    func location(_ passage: Passage) -> Location? {
        locations[passage] ?? locations[Passage(page: passage.page, block: nil)]
    }
}
