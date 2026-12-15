//
//  BStylesheets.swift
//  BroadwayCore
//
//  Created by Kyle Van Essen on 3/3/26.
//

import Synchronization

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
    public func get<Sheet: BStylesheet>(_: Sheet.Type) throws(StylesheetError) -> Sheet {
        let key = Key(type: .init(Sheet.self), traits: traits, themes: themes)
        if let sheet = cache.values.withLock({ $0[key] as? Sheet }) {
            return sheet
        }

        let dependency = Dependency(cache: ObjectIdentifier(cache), key: key)
        let path = Self.path
        if let start = path.firstIndex(of: dependency) {
            let cycle = path[start...].map(\.key.type.debugDescription)
            throw .cyclicDependency(path: cycle + [key.type.debugDescription])
        }

        // A sheet can resolve other sheets, so construction must run outside the lock.
        let sheet: Sheet
        do {
            sheet = try Self.$path.withValue(path + [dependency]) {
                try Sheet(context: SlicingContext(stylesheets: self))
            }
        } catch let error as StylesheetError {
            throw error
        } catch {
            throw .creationFailed(type: key.type.debugDescription, underlying: error)
        }

        // Another lookup may have finished while this one was computing the same sheet.
        return cache.values.withLock { values in
            if let winner = values[key] as? Sheet {
                return winner
            }
            values[key] = sheet
            return sheet
        }
    }

    final class Cache: Sendable {
        fileprivate let values = Mutex<[Key: any BStylesheet]>([:])
    }

    fileprivate struct Key: Hashable {
        let type: TypeIdentifier
        let traits: BTraits
        let themes: BThemes
    }

    /// Only synchronous calls nested inside the current initializer are dependencies.
    /// A copied context can resolve the same type independently, even on another task.
    @TaskLocal private static var path: [Dependency] = []

    private struct Dependency: Equatable {
        let cache: ObjectIdentifier
        let key: Key
    }
}
