import Foundation
import MrReviewAPI

struct ProtocolReader {
    let side: PullSide
    let diff: PullDiff
    let personal: Bool
    var sources = [PullViewerSource]()
    var warnings = [String]()
    private var inputs = [PullViewerInput]()
    private var nodes = [PullProtocolNode]()
    private var nodeIDs = Set<String>()
    private var cases = [PullProtocolCase]()
    private var attempted = Set<Data>()
    private var modules = Set<Data>()
    private var documents = [Data: ProtocolDocument]()
    private var total = 0

    init(side: PullSide, diff: PullDiff, personal: Bool) {
        self.personal = personal
        self.side = side
        self.diff = diff
    }

    var revision: String {
        side == .old ? diff.mergeBase : diff.head
    }

    mutating func snapshot(
        _ target: PullViewerTarget,
        read: (PullSide, String) throws -> Data?,
    ) throws -> PullProtocolSnapshot? {
        let ids = Set(target.fileIDs)
        let members = diff.files.filter { ids.contains($0.id) }.compactMap { $0[side] }.filter {
            let path = Data($0.path.utf8)
            return target.kind == .file ? path == Data(target.path.utf8) : path
                .starts(with: (target.path + "/").utf8)
        }
        if members.isEmpty && target.kind == .file {
            guard personal else { return nil }
            let role = target.path.hasSuffix(".tla") ? "Module" : target.path
                .hasSuffix(".cfg") ? "Configuration" : "Manifest"
            guard try load(target.path, role: role, read: read) != nil else { return nil }
        }

        let directory = target.kind == .folder ? target.path : target.path.split(separator: "/")
            .dropLast().joined(separator: "/")
        let join = { (name: String) in directory.isEmpty ? name : directory + "/" + name }
        let manifestPath = join("manifest.json")
        let manifest = try load(manifestPath, role: "Manifest", read: read)
        if target.kind == .folder, members.isEmpty, manifest == nil {
            return nil
        }
        var declared: ModelManifest?
        if let manifest {
            do { declared = try ModelManifest.decode(manifest.data) }
            catch { warn("Unsupported manifest at \(manifestPath). Open its source to inspect it.")
            }
        }
        // A sibling manifest can describe a different model. Only associate its
        // cases with a selected file when the manifest explicitly names it.
        if target.kind == .file, target.path != manifestPath, let model = declared,
           !([model.module] + model.cases.map(\.config))
               .contains(where: { join($0).utf8.elementsEqual(target.path.utf8) })
        {
            declared = nil
        }
        if let model = declared {
            let module = join(model.module)
            try analyzeModule(module, declared: model.source ?? "tla", depth: 0, read: read)
            let selectedConfig = target.kind == .file && target.path.hasSuffix(".cfg")
            for item in model.cases {
                let path = join(item.config)
                if selectedConfig, !path.utf8.elementsEqual(target.path.utf8) {
                    continue
                }
                let config = try load(path, role: "Configuration", read: read)
                let summary = config?.text ?? "Configuration unavailable."
                if config == nil {
                    warn("Missing configuration \(path).")
                }
                cases.append(PullProtocolCase(
                    name: item.name,
                    expectation: [item.expect, item.outputContains]
                        .compactMap(\.self).joined(separator: " · "),
                    settings: String(summary.prefix(8192)),
                    sourceID: config?.sourceID,
                ))
                if summary.count > 8192 {
                    warn("Settings preview shortened for \(path).")
                }
            }
        } else {
            let paths = target.kind == .file ? [target.path] : members.map(\.path)
            for path in paths.prefix(64)
                where path
                .hasSuffix(".tla") &&
                (target.kind == .file || !path.dropFirst(directory.count + 1).contains("/"))
            {
                try analyzeModule(path, declared: nil, depth: 0, read: read)
            }
            if target.kind == .file, target.path.hasSuffix(".cfg"),
               let config = try load(target.path, role: "Configuration", read: read)
            {
                cases.append(.init(
                    name: target.path.components(separatedBy: "/").last ?? target.path,
                    expectation: "No associated case",
                    settings: String(config.text.prefix(8192)),
                    sourceID: config.sourceID,
                ))
            }
            if target.kind == .folder,
               manifest ==
               nil
            {
                warn("No manifest found at \(manifestPath). Only changed modules are shown.")
            }
        }
        if target.kind == .folder || declared != nil {
            _ = try load(join("README.md"), role: "Author explanation", read: read)
        }
        if inputs.isEmpty {
            warn("No readable supported inputs at \(target.path).")
        }
        return PullProtocolSnapshot(revision: revision, inputs: inputs, nodes: nodes, cases: cases)
    }

    private mutating func warn(_ message: String) {
        if warnings.count < 64 {
            warnings.append("\(side == .old ? "Old" : "New") · \(message)")
        }
    }

    private mutating func load(
        _ path: String,
        role: String,
        read: (PullSide, String) throws -> Data?,
    ) throws -> ProtocolDocument? {
        try Task.checkCancellation()
        let key = Data(path.utf8)
        guard ProtocolViewers.safePath(path)
        else { throw RuleFailure("Invalid protocol input path.") }
        if !attempted.insert(key).inserted {
            return documents[key]
        }
        guard attempted.count <= 128 else { throw RuleFailure("Protocol input limit exceeded.") }
        let data: Data
        do {
            guard let bytes = try read(side, path) else { return nil }
            data = bytes
        } catch {
            if error is CancellationError {
                throw error
            }
            warn("Could not read \(path) at the selected revision.")
            return nil
        }
        guard data.count <= 262_144, total + data.count <= 2 * 1024 * 1024 else {
            warn("Input limit reached at \(path).")
            return nil
        }
        total += data.count
        guard let text = String(data: data, encoding: .utf8), !data.contains(0) else {
            warn("Expected UTF-8 text in \(path).")
            return nil
        }
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        guard lines.count <= 16384, lines.allSatisfy({ $0.utf8.count <= 8192 }) else {
            warn("Line limit reached in \(path).")
            return nil
        }
        let fileID = personal ? nil : diff.files.first { $0[side]?.rawPath == key }?.id
        let sourceID = addSource(
            path: path,
            fileID: fileID,
            lines: lines,
            start: 1,
            end: lines.count,
        )
        let document = ProtocolDocument(
            path: path,
            fileID: fileID,
            data: data,
            text: text,
            lines: lines,
            sourceID: sourceID,
        )
        documents[key] = document
        inputs.append(.init(
            path: path,
            digest: Identity.digest(data),
            role: role,
            sourceID: sourceID,
        ))
        return document
    }

    private mutating func addSource(
        path: String,
        fileID: String?,
        lines: [String],
        start: Int,
        end: Int,
        element: [String] = [],
    ) -> String {
        let id = Identity.key([side.rawValue, revision, path, String(start), String(end)] + element)
        if sources.contains(where: { $0.id == id }) {
            return id
        }
        var last = start
        var size = lines[start - 1].utf8.count
        while last < end, last < start + 95, size + 1 + lines[last].utf8.count <= 8192 {
            size += lines[last].utf8.count + 1
            last += 1
        }
        sources.append(.init(
            id: id,
            side: side,
            revision: revision,
            path: path,
            lines: start ... last,
            fileID: fileID,
            text: lines[(start - 1) ..< last].joined(separator: "\n"),
        ))
        return id
    }

    private mutating func analyzeModule(
        _ path: String,
        declared: String?,
        depth: Int,
        read: (PullSide, String) throws -> Data?,
    ) throws {
        guard modules.insert(Data(path.utf8)).inserted else { return }
        guard depth < 8 else { warn("Module import depth exceeded at \(path)."); return }
        guard let doc = try load(path, role: depth == 0 ? "Module" : "Imported module", read: read)
        else { warn("Module unavailable at \(path)."); return }
        let outline = ProtocolOutline(doc.lines)
        if let declared,
           !(declared == "tla" && !outline.plusCal || declared == "pluscal" && outline.plusCal)
        {
            warn("The declared source language does not match \(path). Inspect its source.")
            return
        }
        if outline
            .partial
        {
            warn(
                "Some syntax in \(path) could not be mapped. Inspect the source for the complete specification.",
            )
        }
        for entry in outline.entries {
            guard nodes.count < 512
            else { warn("Protocol element limit reached at \(path)."); break }
            let ref = addSource(
                path: path,
                fileID: doc.fileID,
                lines: doc.lines,
                start: entry.start,
                end: entry.end,
                element: [entry.kind, entry.name],
            )
            guard nodeIDs.insert(ref).inserted else {
                warn("Repeated declaration in \(path) at line \(entry.start).")
                continue
            }
            nodes.append(.init(
                id: ref,
                name: entry.name,
                kind: entry.kind,
                detail: entry.detail,
                bodyDigest: entry.digest,
                sourceID: ref,
                reads: entry.reads,
                writes: entry.writes,
            ))
        }
        let prefix = path.split(separator: "/").dropLast().joined(separator: "/")
        for name in outline.imports {
            try analyzeModule(
                (prefix.isEmpty ? "" : prefix + "/") + name + ".tla",
                declared: nil,
                depth: depth + 1,
                read: read,
            )
        }
    }
}

private struct ProtocolDocument {
    let path: String
    let fileID: String?
    let data: Data
    let text: String
    let lines: [String]
    let sourceID: String
}

private struct ModelManifest: Decodable {
    struct Case: Decodable {
        let name: String
        let config: String
        let expect: String
        let outputContains: String?
    }

    let source: String?
    let module: String
    let cases: [Case]

    static func decode(_ data: Data) throws -> Self {
        let value = try JSONDecoder().decode(Self.self, from: data)
        func filename(_ name: String, suffix: String) -> Bool {
            ProtocolViewers.safePath(name) && !name.contains("/") && name.hasSuffix(suffix) && name
                .utf8.count <= 255
        }
        guard value.cases.count <= 64, filename(value.module, suffix: ".tla"),
              Set(value.cases.map(\.name)).count == value.cases.count,
              value.cases.allSatisfy({ !$0.name.isEmpty && $0.name.utf8.count <= 256 && filename(
                  $0.config,
                  suffix: ".cfg",
              ) })
        else { throw RuleFailure("Unsupported manifest.") }
        return value
    }
}
