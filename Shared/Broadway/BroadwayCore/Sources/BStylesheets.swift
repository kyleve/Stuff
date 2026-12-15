//
//  BStylesheets.swift
//  BroadwayCore
//
//  Created by Kyle Van Essen on 3/3/26.
//

/// Resolves stylesheets for a snapshot of a context's merged traits and themes.
public struct BStylesheets: Equatable, Sendable {
    let traits: BTraits
    let themes: BThemes
    @EquatableIgnored private var cache: Cache

    init(traits: BTraits, themes: BThemes, cache: Cache) {
        self.traits = traits
        self.themes = themes
        self.cache = cache
    }

    /// Returns the cached stylesheet of the given type, creating it lazily if needed.
    ///
    /// - Throws: ``StylesheetError/cyclicDependency(path:)`` if creation triggers
    ///   a dependency cycle, or ``StylesheetError/creationFailed(type:underlying:)``
    ///   if the stylesheet's initializer throws.
    @MainActor
    public func get<Sheet: BStylesheet>(_: Sheet.Type) throws(StylesheetError) -> Sheet {
        let key = Key(type: .init(Sheet.self), traits: traits, themes: themes)
        if let sheet = cache.values[key] as? Sheet {
            return sheet
        }

        if let start = cache.path.firstIndex(of: key) {
            let cycle = cache.path[start...].map(\.type.debugDescription)
            throw .cyclicDependency(path: cycle + [key.type.debugDescription])
        }

        // Initializers resolve dependencies synchronously, so this stack belongs
        // to the current lookup and unwinds even when a nested initializer throws.
        cache.path.append(key)
        defer { cache.path.removeLast() }

        do {
            let sheet = try Sheet(context: SlicingContext(stylesheets: self))
            cache.values[key] = sheet
            return sheet
        } catch let error as StylesheetError {
            throw error
        } catch {
            throw .creationFailed(type: key.type.debugDescription, underlying: error)
        }
    }

    @MainActor
    final class Cache {
        fileprivate var values: [Key: any BStylesheet] = [:]
        fileprivate var path: [Key] = []

        nonisolated init() {}
    }

    fileprivate struct Key: Hashable {
        let type: TypeIdentifier
        let traits: BTraits
        let themes: BThemes
    }
}
