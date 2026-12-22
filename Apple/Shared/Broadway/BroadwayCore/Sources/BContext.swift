//
//  BContext.swift
//  BroadwayCore
//
//  Created by Kyle Van Essen on 3/3/26.
//

/// The root environment container that flows through the view hierarchy,
/// carrying the current ``BTraits`` and ``BThemes``. Copies share cached
/// stylesheets while keeping their own inputs.
public struct BContext: Equatable, Sendable {
    public init(
        traits: BTraits,
        overrides: BTraits.Overrides = .init(),
        themes: BThemes = .init(),
    ) {
        baseTraits = traits
        traitOverrides = overrides
        self.themes = themes
    }

    init() {
        self.init(traits: BTraits())
    }

    public var traitOverrides: BTraits.Overrides

    public var traits: BTraits {
        baseTraits.merging(with: traitOverrides)
    }

    /// The current trait values (accessibility, size class, etc.).
    public var baseTraits: BTraits

    /// The current theme values.
    public var themes: BThemes

    /// A resolver for the merged traits and themes at the time of this read.
    public var stylesheets: BStylesheets {
        BStylesheets(traits: traits, themes: themes, cache: stylesheetCache)
    }

    @EquatableIgnored private var stylesheetCache = BStylesheets.Cache()
}
