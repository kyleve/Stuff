import Foundation
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

/// Exercise real framing, shutdown and dispatch against a private executable.
/// No test changes the process environment, starts Codex or reads a real session.
struct ACPPeerFixture: Sendable {
    let root = URL.temporaryDirectory.resolvingSymlinksInPath().appending(path: UUID().uuidString)
    let series = "2026-12-06-review"
    let thread = UUID().uuidString.lowercased()
    var path: String {
        "Plans/" + series
    }

    var checkout: URL {
        root.appending(path: "checkout with spaces")
    }

    var installation: Installation {
        Installation(
            checkout: checkout,
            parent: root.appending(path: "private"),
        )
    }

    var adapter: URL {
        root.appending(path: "peer")
    }

    var wrapper: URL {
        root.appending(path: "read-only")
    }

    var environment: [String: String] {
        ["MR_REVIEW_CODEX": "/usr/bin/true", "MR_REVIEW_CODEX_WRAPPER": wrapper.path]
    }

    init(_ scenario: String = "answer") throws {
        let plan = checkout.appending(path: path)
        try FileManager.default.createDirectory(at: plan, withIntermediateDirectories: true)
        try Data("# Review\n".utf8).write(to: plan.appending(path: "README.md"))
        _ = try ReviewTree(checkout: checkout, series: series).git("init", "-q")
        try write("scenario", scenario)
        try write("thread", thread)
        try write("peer", Self.script)
        try write("policy.json", #"{"fixture":"trusted"}"#)
        try write("batch-codex", "#!/bin/sh\nexit 1\n")
        try write("read-only", "#!/bin/sh\nexit 1\n")
        for file in [wrapper, adapter] {
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o700],
                ofItemAtPath: file.path,
            )
        }
    }

    func remove() {
        do { try FileManager.default.removeItem(at: root) }
        catch { Issue.record(error) }
    }

    func write(_ file: String, _ value: String = "") throws {
        try Data(value.utf8).write(to: root.appending(path: file), options: .atomic)
    }

    func read(_ file: String) throws -> String {
        try String(contentsOf: root.appending(path: file), encoding: .utf8)
    }

    func waitFor(_ file: String) async throws {
        let deadline = ContinuousClock.now + .seconds(10)
        while !FileManager.default.fileExists(atPath: root.appending(path: file).path) {
            guard ContinuousClock.now < deadline
            else { throw HostProblem("Peer never reached " + file) }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    func agent() throws -> CodexAgent {
        try CodexAgent(installation: installation, adapter: adapter.path, environment: environment)
    }

    func command(_ action: String, _ flags: String...) async throws -> Data {
        try await AgentCommand.run(
            ["agent", action, path] + flags,
            installation: installation,
            environment: environment,
        )
    }

    func bind() async throws -> AgentRoute {
        try await JSONDecoder().decode(AgentRoute.self, from: command("bind", "--thread", thread))
    }

    func preview() throws -> String {
        let library = try PlanLibrary(root: checkout)
        return try ReviewTree(checkout: checkout, series: series).previewBatch(
            library: library,
            requestIDs: [],
        ).id
    }

    func batch(_ request: String) async throws -> [String: String] {
        try await JSONDecoder().decode(
            [String: String].self,
            from: command("batch", "--request", request, "--acp", adapter.path),
        )
    }

    /// The peer checks the selected checkout, conversation and permissions.
    /// Its transcript survives process exit, including failures before disclosure.
    private static let script = #"""
    #!/usr/bin/env ruby
    require 'json'
    require 'timeout'
    # Bound a broken handshake even if the client is stuck in a blocking read.
    Thread.new { sleep 25; exit! 1 }
    STDOUT.sync = true
    question_directory = ENV['MR_REVIEW_AGENT_CWD']
    if question_directory
      raise unless File.identical?(Dir.pwd, question_directory) && Dir.empty?(Dir.pwd)
      raise if File.identical?(Dir.pwd, ENV.fetch('MR_REVIEW_CHECKOUT'))
    end
    Dir.chdir(__dir__)
    scenario = File.read('scenario')
    origin = File.read('thread')
    child = '11111111-1111-4111-8111-111111111111'
    mode = ENV.fetch('INITIAL_AGENT_MODE')
    batch = mode == 'workspace-write'
    raise unless ENV.fetch('MR_REVIEW_CODEX') == '/usr/bin/true'
    raise unless File.identical?(ENV.fetch('CODEX_PATH'), batch ? 'batch-codex' : 'read-only')
    raise unless ENV['CODEX_CONFIG'] == (batch ? '{"features":{"goals":false}}' : File.read('policy.json'))
    raise unless batch || mode == 'permission-profile:mr-review'

    def send_packet(fields)
      puts JSON.generate(fields.merge(jsonrpc: '2.0'))
    end

    def update(session, kind, text, message = 'final')
      send_packet(method: 'session/update', params: {sessionId: session, update: {
        sessionUpdate: kind, messageId: message, _meta: {jetbrains: {air: {phase: message == 'progress' ? 'commentary' : 'final_answer'}}}, content: {type: 'text', text: text}
      }})
    end

    session = nil
    STDIN.each_line do |line|
      request = JSON.parse(line)
      raise unless request['jsonrpc'] == '2.0'
      id, method, params = request.values_at('id', 'method', 'params')
      File.open('methods', 'a') { |log| log.puts method }
      case method
      when 'initialize'
        raise unless params['clientCapabilities'] == {'_meta' => {'jetbrains' => {'air' => {}}}}
        capabilities = scenario == 'no-fork' ? {} : {fork: {}, resume: {}}
        send_packet(id: id, result: {
          protocolVersion: 1,
          agentInfo: {name: '@agentclientprotocol/codex-acp', version: scenario == 'old' ? '1.0.0' : '2.13.0'},
          agentCapabilities: {sessionCapabilities: capabilities}
        })
      when 'session/fork', 'session/new', 'session/resume'
        expected = batch ? ENV.fetch('MR_REVIEW_CHECKOUT') : ENV.fetch('MR_REVIEW_AGENT_CWD')
        raise unless params['cwd'] == expected && params['mcpServers'] == []
        raise unless params['sessionId'] == (method == 'session/new' ? nil : origin)
        raise unless batch == (method == 'session/resume')
        if scenario == 'busy' || scenario == 'failed-fork'
          send_packet(id: id, error: {code: -32000, message: 'private detail', data: {
            reason: scenario == 'busy' ? 'thread_active_writer' : 'unavailable'
          }})
          next
        end
        session = batch ? origin : child
        session = batch ? child : origin if scenario == 'wrong-session'
        current = scenario == 'unsafe-mode' ? 'danger-full-access' : mode
        result = {modes: {currentModeId: current, availableModes: [{id: mode}]}}
        result[:sessionId] = session unless batch && scenario != 'wrong-session'
        send_packet(id: id, result: result)
      when 'session/set_mode'
        raise unless params == {'sessionId' => session, 'modeId' => mode}
        update(session, 'agent_message_chunk', 'earlier history')
        if scenario == 'mode-changed'
          send_packet(method: 'session/update', params: {sessionId: session, update: {
            sessionUpdate: 'current_mode_update', currentModeId: 'danger-full-access'
          }})
        end
        if scenario == 'pause'
          File.write('paused', '')
          Timeout.timeout(12) { sleep 0.01 until File.exist?('continue') }
        end
        send_packet(id: id, result: {})
      when 'session/prompt'
        raise unless params['sessionId'] == session && params['prompt'].size == 1
        File.write('prompt', params['prompt'].first.fetch('text'))
        if scenario == 'replay-only'
          send_packet(id: id, result: {stopReason: 'end_turn'})
          next
        end
        update(session, 'agent_message_chunk', 'checking', 'progress')
        if scenario == 'progress-only'
          update(session, 'agent_message_chunk', 'private warning', nil)
          send_packet(id: id, result: {stopReason: 'end_turn'})
          next
        end
        update(session, 'agent_message_chunk', 'One ')
        next if scenario == 'cancel'
        if scenario == 'truncated'
          print '{"jsonrpc":"2.0"'
          exit
        end
        update(origin + '-other', 'agent_message_chunk', 'wrong conversation')
        update(session, 'agent_thought_chunk', 'private reasoning')
        update(session, 'tool_call', 'tool output')
        send_packet(id: 'permission', method: 'session/request_permission', params: {sessionId: session})
        denial = JSON.parse(STDIN.readline)
        raise unless denial['id'] == 'permission' && denial.dig('result', 'outcome', 'outcome') == 'cancelled'
        send_packet(id: 'write', method: 'fs/write_text_file', params: {sessionId: session})
        refusal = JSON.parse(STDIN.readline)
        raise unless refusal['id'] == 'write' && refusal.dig('error', 'code') == -32601
        update(session, 'agent_message_chunk', scenario == 'oversize' ? 'x' * 65536 : 'answer.')
        update(session, 'agent_message_chunk', 'private warning', nil)
        send_packet(id: scenario == 'wrong-id' ? id + 1 : id,
                    result: {stopReason: scenario == 'unfinished' ? 'max_tokens' : 'end_turn'})
      when 'session/cancel'
        raise unless params['sessionId'] == session
        File.write('cancelled', session)
        exit
      else
        raise
      end
    end
    """#
}
