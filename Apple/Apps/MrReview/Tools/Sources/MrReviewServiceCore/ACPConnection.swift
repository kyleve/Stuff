import Darwin
import Foundation

/// One stdio connection per turn. Parsing, partial writes and shutdown run on
/// this private queue. The library remains free to revoke or transfer a job.
actor ACPConnection {
    typealias Object = [String: Any]
    private nonisolated let queue = DispatchSerialQueue(label: "com.stuff.mrreview.acp")
    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    private let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    private var pending = Data()
    private var nextID = 0
    private var session: String?
    private var mode: String?
    private var answer = ""
    private var messageID: String?
    private var deadline = ContinuousClock.now
    private let invalid = HostProblem("Codex returned an incomplete or unsupported ACP response.")
    private let unavailable =
        HostProblem(
            "The ACP connection ended. Check the adapter, Codex sign-in and linked conversation on the Mac.",
        )

    func turn(
        executable: URL,
        environment: [String: String],
        directory: URL,
        origin: String?,
        batch: Bool,
        prompt: String,
        authorize: @Sendable () async throws -> Void,
    ) async throws -> String {
        process.executableURL = executable
        process.environment = environment
        process.currentDirectoryURL = batch ? executable.deletingLastPathComponent() : directory
        process.standardInput = input
        process.standardOutput = output
        // Adapter diagnostics may include questions, credentials or local paths.
        process.standardError = FileHandle.nullDevice
        try Task.checkCancellation()
        try process.run()
        defer { closeSession() }
        let writer = input.fileHandleForWriting.fileDescriptor
        guard fcntl(writer, F_SETNOSIGPIPE, 1) == 0,
              fcntl(writer, F_SETFL, O_NONBLOCK) == 0 else { throw unavailable }
        deadline = .now + .seconds(90)
        // This adapter exposes the Codex message phase through its AIR metadata
        // extension. Request that metadata without offering any client tools.
        let capabilities: Object = ["_meta": ["jetbrains": ["air": Object()]]]
        let hello = try call("initialize", [
            "protocolVersion": 1,
            "clientCapabilities": capabilities,
            "clientInfo": ["name": "mr-review", "version": "1"],
        ])
        guard hello["protocolVersion"] as? Int == 1,
              let info = hello["agentInfo"] as? Object,
              info["name"] as? String == "@agentclientprotocol/codex-acp",
              info["version"] as? String == "2.13.0"
        else {
            throw HostProblem("Use @agentclientprotocol/codex-acp 2.13.0 for this Mr Review build.")
        }
        var parameters: Object = ["cwd": directory.path, "mcpServers": [Object]()]
        let method: String
        if let origin {
            method = batch ? "resume" : "fork"
            let capabilities = hello["agentCapabilities"] as? Object
            let sessions = capabilities?["sessionCapabilities"] as? Object
            guard sessions?[method] is Object else { throw invalid }
            parameters["sessionId"] = origin
        } else {
            guard !batch else { throw invalid }
            method = "new"
        }
        let opened = try call("session/" + method, parameters)
        guard let id = (opened["sessionId"] as? String) ?? (batch ? origin : nil),
              let uuid = UUID(uuidString: id),
              batch ? uuid == origin.flatMap(UUID.init(uuidString:)) : uuid != origin
                  .flatMap(UUID.init(uuidString:))
        else { throw invalid }
        session = id
        let desired = batch ? "workspace-write" : "permission-profile:mr-review"
        guard let modes = opened["modes"] as? Object,
              batch || modes["currentModeId"] as? String == desired,
              let choices = modes["availableModes"] as? [Object],
              choices.contains(where: { $0["id"] as? String == desired })
        else {
            throw HostProblem(
                "Codex did not offer the required permission mode. No question was sent.",
            )
        }
        mode = desired
        _ = try call("session/set_mode", ["sessionId": id, "modeId": desired])
        // A fork may have taken seconds to open. A newer assignment or a
        // revoked grant must prevent disclosure even if we would drop the reply.
        try await authorize()
        try Task.checkCancellation()
        deadline = .now + .seconds(batch ? 3600 : 300)
        let result = try call("session/prompt", [
            "sessionId": id,
            "prompt": [["type": "text", "text": prompt]],
        ])
        guard result["stopReason"] as? String == "end_turn",
              !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw invalid }
        session = nil
        return answer
    }

    private func call(_ method: String, _ params: Object) throws -> Object {
        nextID += 1
        try send(["id": nextID, "method": method, "params": params])
        while true {
            let packet = try receive()
            guard packet["jsonrpc"] as? String == "2.0" else { throw invalid }
            if let name = packet["method"] as? String {
                if let id = packet["id"] {
                    // This client offers no file, terminal, elicitation or
                    // approval capabilities. Never approve a tool on behalf of a reviewer.
                    if name == "session/request_permission" {
                        try send(["id": id, "result": ["outcome": ["outcome": "cancelled"]]])
                    } else {
                        try send([
                            "id": id,
                            "error": [
                                "code": -32601,
                                "message": "Unsupported client method",
                            ] as Object,
                        ])
                    }
                } else if name == "session/update", let params = packet["params"] as? Object,
                          params["sessionId"] as? String == session, session != nil,
                          let event = params["update"] as? Object
                {
                    try update(event, collecting: method == "session/prompt")
                }
                continue
            }
            guard packet["id"] as? Int == nextID else { throw invalid }
            if let error = packet["error"] as? Object {
                if (error["data"] as? Object)?["reason"] as? String == "thread_active_writer" {
                    throw HostProblem(
                        "Codex already has this conversation open. Paste the approved batch request there or retry after the writer closes.",
                    )
                }
                throw unavailable
            }
            guard let result = packet["result"] as? Object else { throw invalid }
            return result
        }
    }

    private func update(_ event: Object, collecting: Bool) throws {
        let kind = event["sessionUpdate"] as? String
        if kind == "current_mode_update", let mode, event["currentModeId"] as? String != mode {
            throw invalid
        }
        guard collecting, kind == "agent_message_chunk",
              let content = event["content"] as? Object, content["type"] as? String == "text",
              let text = content["text"] as? String else { return }
        // Never append replayed history, tool output or private reasoning.
        // Codex can emit progress messages before its final answer.
        // Diagnostics can arrive on the same channel, even after a valid
        // answer. Require explicit final-answer provenance before storing text.
        guard let id = event["messageId"] as? String, !id.isEmpty,
              let meta = event["_meta"] as? Object,
              let extensions = meta["jetbrains"] as? Object,
              let air = extensions["air"] as? Object,
              air["phase"] as? String == "final_answer" else { return }
        guard messageID == nil || id == messageID else { throw invalid }
        messageID = id
        guard answer.utf8.count + text.utf8.count <= 64 * 1024 else { throw invalid }
        answer += text
    }

    private func ready(_ fd: Int32, _ events: Int16) throws {
        var descriptor = pollfd(fd: fd, events: events, revents: 0)
        while true {
            try Task.checkCancellation()
            guard ContinuousClock.now < deadline else { throw unavailable }
            let result = poll(&descriptor, 1, 100)
            if result < 0, errno != EINTR {
                throw unavailable
            }
            if result > 0 {
                guard descriptor.revents & events != 0 else { throw unavailable }
                return
            }
        }
    }

    private func send(_ packet: Object) throws {
        var value = packet
        value["jsonrpc"] = "2.0"
        var bytes = try JSONSerialization.data(withJSONObject: value)
        bytes.append(10)
        let fd = input.fileHandleForWriting.fileDescriptor
        try bytes.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
            guard let base = buffer.baseAddress else { throw invalid }
            var offset = 0
            while offset < buffer.count {
                try ready(fd, Int16(POLLOUT))
                let n = Darwin.write(fd, base.advanced(by: offset), buffer.count - offset)
                if n < 0, errno == EINTR || errno == EAGAIN {
                    continue
                }
                guard n > 0 else { throw unavailable }
                offset += n
            }
        }
    }

    private func receive() throws -> Object {
        let reader = output.fileHandleForReading
        var scanned = pending.startIndex
        while true {
            try Task.checkCancellation()
            guard ContinuousClock.now < deadline else { throw unavailable }
            if let end = pending[scanned...].firstIndex(of: 10) {
                let line = pending[..<end]
                pending = pending.dropFirst(line.count + 1)
                guard let object = try JSONSerialization.jsonObject(with: line) as? Object
                else { throw invalid }
                return object
            }
            guard pending.count <= 8 * 1024 * 1024 else { throw invalid }
            try ready(reader.fileDescriptor, Int16(POLLIN))
            // FileHandle can wait for the entire count on a live pipe. Read
            // once so a short JSON line lets the peer wait for our next request.
            var data = [UInt8](repeating: 0, count: 65536)
            let count = Darwin.read(reader.fileDescriptor, &data, data.count)
            if count < 0, errno == EINTR {
                continue
            }
            guard count > 0 else { throw unavailable }
            let previous = pending.count
            pending.append(contentsOf: data.prefix(count))
            scanned = pending.startIndex + previous
        }
    }

    private func closeSession() {
        if let session, process.isRunning,
           var cancel = try? JSONSerialization.data(withJSONObject: [
               "jsonrpc": "2.0",
               "method": "session/cancel",
               "params": ["sessionId": session],
           ] as Object)
        {
            cancel.append(10)
            // The pipe is nonblocking. EOF also asks codex-acp to release its writer.
            try? input.fileHandleForWriting.write(contentsOf: cancel)
        }
        try? input.fileHandleForWriting.close()
        let grace = ContinuousClock.now + .seconds(2)
        while process.isRunning, ContinuousClock.now < grace {
            usleep(10000)
        }
        if process.isRunning {
            process.terminate()
        }
        try? output.fileHandleForReading.close()
    }
}
