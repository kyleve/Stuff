//
//  BStylesheet.swift
//  BroadwayCore
//
//  Created by Kyle Van Essen on 3/31/26.
//

/// A type that computes derived style values from a ``SlicingContext``.
///
/// Initializers must derive their result from the supplied context without
/// side effects. Concurrent cache misses can run the same initializer more
/// than once. Resolve dependencies synchronously through `context.stylesheets`.
public protocol BStylesheet: Equatable, Sendable {
    init(context: SlicingContext) throws
}

/// A stylesheet and its dependencies always see the same inputs.
public struct SlicingContext {
    public var traits: BTraits {
        stylesheets.traits
    }

    public var themes: BThemes {
        stylesheets.themes
    }

    public let stylesheets: BStylesheets
}
