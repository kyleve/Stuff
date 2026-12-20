import SwiftUI
import WhereCore
import WherePresentation

struct RegionCardProgress: View {
    let recordedDays: Int
    let estimatedDays: DayBounds?
    let yearLength: Int
    let barHeight: CGFloat
    let contentTint: Color
    let securityPrintTint: Color
    let estimatedProgressOpacity: Double

    var body: some View {
        Capsule()
            .fill(.quaternary)
            .frame(height: barHeight)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        if let estimatedFraction {
                            Capsule()
                                .fill(securityPrintTint.opacity(
                                    estimatedProgressOpacity,
                                ))
                                .frame(width: proxy.size.width * estimatedFraction)
                            if let lowerFraction {
                                Capsule()
                                    .fill(securityPrintTint.opacity(
                                        estimatedProgressOpacity,
                                    ))
                                    .frame(width: proxy.size.width * lowerFraction)
                                Rectangle()
                                    .fill(securityPrintTint)
                                    .frame(width: barHeight / 3)
                                    .offset(x: proxy.size.width * lowerFraction)
                            }
                        }
                        Capsule()
                            .fill(contentTint)
                            .frame(width: proxy.size.width * recordedFraction)
                    }
                    .frame(width: proxy.size.width, height: barHeight, alignment: .leading)
                    .clipShape(.capsule)
                }
            }
            .frame(height: barHeight)
            .accessibilityHidden(true)
    }

    var recordedFraction: Double {
        fraction(for: recordedDays)
    }

    var estimatedFraction: Double? {
        estimatedDays.map { fraction(for: $0.upper) }
    }

    var lowerFraction: Double? {
        guard let estimatedDays, !estimatedDays.isExact else { return nil }
        return fraction(for: estimatedDays.lower)
    }

    private func fraction(for days: Int) -> Double {
        guard yearLength > 0 else { return 0 }
        return min(1, max(0, Double(days) / Double(yearLength)))
    }
}

#if DEBUG
    #Preview("Region card") {
        RegionSummaryCard(
            regionDays: RegionDays(region: .california, days: 148),
            caption: "Home base",
            year: 2026,
        )
        .whereBroadwayRoot()
    }
#endif
