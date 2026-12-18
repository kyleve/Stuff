# frozen_string_literal: true

# Keep help usable before Xcode setup. Run SwiftPM only against the trusted
# installation, even when the operator supplies a different data checkout.
module MrReviewLauncher
  HELP = <<~HELP
    Usage: ./mr-review [--checkout ABSOLUTE_PATH] COMMAND

    agent bind Plans/SERIES (--current | --thread CODEX_UUID | --fresh)
                                     Trust this checkout for Codex. Link a conversation or use fresh sessions
    agent show|unbind Plans/SERIES   Inspect or remove the private connection
    agent batch Plans/SERIES --request ID --acp ABSOLUTE_PATH
                                     Send an approved batch to the linked conversation with workspace writes
    server-app --trial | --install   Verify a disposable app or install it for the current service
    installed COMMAND                Use the CLI, checkout and home of the installed login service
    release --commit SHA [--mac] [--service] [--phone] [--publish]
                                     Preview a release from this trusted installation. See release --help
    serve [--port PORT] [--acp ABSOLUTE_PATH] [--tailscale HOST --socket ABSOLUTE_PATH]
                                     Serve HTTPS on 127.0.0.1 (default 8787)
                                     Optionally accept Tailscale Serve on a private Unix socket
    launch-agent [serve options]     Print a per-user launchd plist. See Apple/Apps/MrReview/Tools/Supervision.md
    evidence import PR_REVIEW_URL --side old|new --run UUID
                                     Attach an independently captured protocol run to this comparison
    maintenance pause|status Plans/SERIES [--worktree UUID]
                                     Pause before a multi-file repair or inspect its pause ID
    maintenance resume Plans/SERIES --pause UUID [--worktree UUID]
                                     Verify saved records and explicitly resume this pause
    worktree list                     Inspect additional standalone plan checkouts and review IDs
    worktree add LABEL ABSOLUTE_PATH  Share a worktree with all paired devices
    worktree retire UUID [--confirm TOKEN]
                                     Preview removal first, then use its confirmation token
    repository list                  List repositories shared with every paired device
    repository enable|retire OWNER/REPO
                                     Add or remove a GitHub source on this mini
    plan register|lookup OWNER/REPO Plans/SERIES [--revision ID]
                                     Associate a served plan with a repository or inspect its link
    plan retire OWNER/REPO Plans/SERIES
                                     Remove the association and keep the standalone plan
    pull read OWNER/REPO NUMBER      Open a verified PR and print its review as JSON
    code-recover OWNER/REPO NUMBER [--discarded OPERATION_UUID]    Check a retired delivery without posting
    code-origin OWNER/REPO NUMBER THREAD_UUID|remove    Link or unlink the private PR conversation
    rules explain PINNED_FILE_URL    Explain active settings and any temporary file override
    rules preview PINNED_URL --base SHA [--head]
                                     Compare candidate JSON from stdin or settings on the pinned head
    status                           Show local readiness and registration
    pair [--local]                   Replace the five-minute owner code. Prefer Serve unless --local
    devices                          List paired devices and their IDs
    revoke ID                        Revoke a device grant
    list                             Print the plan inventory as JSON
    read SERIES [--worktree UUID]    Print a plan and its input inventory as JSON
    prepare Plans/SERIES --out FILE [--reconcile]
                                     Compare exact inputs and save a private request
    record Plans/SERIES --request FILE --name TITLE --author NAME [--order IDS --base ID]
                                     Read reasons from stdin and install the prepared revision
    history Plans/SERIES             List validated revisions, including forks
    check Plans/SERIES               Check the archive and require a single timeline
    source Plans/SERIES/PATH --revision ID
                                     Print the captured file's repository-relative path
    discussion|guidance list Plans/SERIES [--revision ID]
                                     Read current events and placement as JSON
    discussion|guidance apply Plans/SERIES (--owner | --agent NAME) [--series-identity ID]
                                     Apply a typed JSON action from stdin
    batch preview Plans/SERIES [--items IDS | --publication-only]
    batch show|publish-check Plans/SERIES --request ID
    batch start-edit|reply Plans/SERIES --request ID --agent NAME
                                     Read the exact operation from stdin for writes
    clearance inputs|check|watch|stop Plans/SERIES
    clearance sign-off|complete|prepare-push|verify Plans/SERIES
                                     Except inputs and stop, read private review JSON from stdin
    link Plans/SERIES/PAGE.md [--worktree UUID] [--section ANCHOR] [--revision ID] [--from ID] [--thread ID | --note ID]
                                     Print a verified Mr Review destination
    audit-0011                       Check a stopped 0011 backup for unresolved GitHub actions
    export-drafts                    Print private draft versions as JSON while stopped
    upgrade-api --from OLD_API --confirm  Advance a stopped, compatible registration
    reset --preview | --confirm
                                     Clear review progress and preferences while stopped, keeping pairing and private work

    FILE must be absolute in a private directory outside the checkout (mktemp -d).
    Use full IDs, comma separated for --order. See the guide for reconciliation.
    SERIES is the plan directory name. Run serve before pairing. Enter the
    address and private code only in Mr Review. Each device gets owner access
    to all plans, including future ones. Never post the code.
    Stop with Ctrl-C. See Apple/Apps/MrReview/Tools/README.md for installation and recovery.
  HELP

  def self.run(args, root, tools)
    return puts(HELP) || 0 if [%w[-h], %w[--help], %w[help]].include?(args)

    if args.first == 'server-app'
      Dir.chdir(root)
      exec('python3', '-I', '-B', File.join(tools, 'ServerApp', 'install.py'), root, *args.drop(1))
    end

    if %w[release installed].include?(args.first)
      Dir.chdir(root)
      script, extra = args.first == 'release' ? ['release.py', [root]] : ['release_service.py', []]
      exec({ 'PYTHONPATH' => nil }, 'python3', '-B', '-s', File.join(tools, 'MacUpdates', script), *extra, *args.drop(1))
    end

    checkout = root
    if args.first == '--checkout'
      args = args.drop(1)
      checkout = args.shift
      return usage unless checkout&.start_with?('/')
    end
    supervised = args.first == 'launch-agent'
    args = ['serve', *args.drop(1)] if supervised
    return usage unless valid?(args)

    scratch = File.join(tools, '.build')
    build = ['swift', 'build', '--package-path', tools,
             '--disable-automatic-resolution', '--product', 'mr-review']
    Dir.chdir(root)
    return 1 unless system(*build, out: $stderr)

    if args.include?('--acp')
      ENV['MR_REVIEW_CODEX_WRAPPER'] = File.join(tools, 'ACP', 'review-codex')
      ENV['MR_REVIEW_CODEX'] ||= ENV.fetch('PATH').split(File::PATH_SEPARATOR)
                                    .select { |dir| dir.start_with?('/') }
                                    .map { |dir| File.join(dir, 'codex') }.find { |path| File.executable?(path) }
    end
    binary = File.join(scratch, 'debug', 'mr-review')
    if supervised
      require_relative 'launch_agent'
      return MrReviewLaunchAgent.print_job(binary, root, checkout, args)
    end
    exec(binary, checkout, *args)
  end

  def self.valid?(args)
    command, *rest = args
    case command
    when 'serve'
      return false unless options?(['serve', *rest], %w[--port --acp --tailscale --socket], [])

      flags = rest.each_slice(2).to_h
      host = flags['--tailscale']
      socket = flags['--socket']
      if host || socket
        label = /[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?/
        return false unless host&.match?(/\A#{label}\.#{label}\.ts\.net\z/) && socket&.start_with?('/') && socket.bytesize <= 103
      end
      port = flags['--port']
      (!flags['--acp'] || flags['--acp'].start_with?('/')) &&
        (!port || (port.match?(/\A[1-9]\d{0,4}\z/) && (1024..65_535).cover?(port.to_i)))
    when 'maintenance'
      rest = rest[0...-2] if rest[-2] == '--worktree'
      (rest.length == 2 && %w[pause status].include?(rest.first)) ||
        (rest.length == 4 && rest.first == 'resume' && rest[2] == '--pause')
    when 'evidence'
      rest.length == 6 && rest.first == 'import' && rest[2] == '--side' && %w[old new].include?(rest[3]) && rest[4] == '--run'
    when 'rules'
      (rest.length == 2 && rest.first == 'explain') ||
        (rest.first == 'preview' && rest[2] == '--base' && rest[3]&.match?(/\A[0-9a-f]{40}\z/) &&
          (rest.length == 4 || (rest.length == 5 && rest.last == '--head')))
    when 'worktree'
      rest == ['list'] ||
        (rest.length == 3 && rest.first == 'add' && rest.last.start_with?('/')) ||
        (rest.first == 'retire' && (rest.length == 2 || (rest.length == 4 && rest[2] == '--confirm')))
    when 'repository'
      rest == ['list'] || (rest.length == 2 && %w[enable retire].include?(rest.first))
    when 'plan'
      (rest.length == 3 && rest.first == 'retire') ||
        (rest.length >= 3 && %w[register lookup].include?(rest.first) && options?(rest.drop(2), ['--revision'], []))
    when 'pull'
      rest.length == 3 && rest.first == 'read' && rest.last.match?(/\A[1-9][0-9]*\z/)
    when 'agent'
      case rest.first
      when 'show', 'unbind'
        rest.length == 2
      when 'bind'
        (rest.length == 3 && %w[--fresh --current].include?(rest.last)) || options?(rest.drop(1), %w[--thread], %w[--thread])
      when 'batch'
        options?(rest.drop(1), %w[--request --acp], %w[--request --acp])
      else
        false
      end
    when 'pair'
      rest.empty? || rest == ['--local']
    when 'status', 'list', 'devices', 'export-drafts', 'audit-0011'
      rest.empty?
    when 'read'
      !rest.first.to_s.empty? && (rest.length == 1 || (rest.length == 3 && rest[1] == '--worktree'))
    when 'revoke'
      rest.length == 1 && !rest.first.empty?
    when 'history', 'check'
      rest.length == 1
    when 'source'
      rest.length == 3 && rest[1] == '--revision'
    when 'prepare'
      [3, 4].include?(rest.length) && rest[1] == '--out' && (rest.length == 3 || rest.last == '--reconcile')
    when 'record'
      options?(rest, %w[--request --name --author --order --base], %w[--request --name --author])
    when 'discussion', 'guidance'
      case rest.first
      when 'list'
        options?(rest.drop(1), %w[--revision], [])
      when 'apply'
        if rest[2] == '--owner'
          options?(rest.drop(2), %w[--series-identity], [])
        else
          options?(rest.drop(1), %w[--agent --series-identity], %w[--agent])
        end
      else
        false
      end
    when 'clearance'
      rest.length == 2 && %w[inputs check watch stop sign-off complete prepare-push verify].include?(rest.first)
    when 'batch'
      case rest.first
      when 'preview'
        (rest.length == 3 && rest.last == '--publication-only') || options?(rest.drop(1), %w[--items], [])
      when 'show', 'publish-check'
        options?(rest.drop(1), %w[--request], %w[--request])
      when 'start-edit', 'reply'
        options?(rest.drop(1), %w[--request --agent], %w[--request --agent])
      else
        false
      end
    when 'link'
      options?(rest, %w[--section --revision --from --thread --note --worktree], [])
    when 'upgrade-api'
      rest.length == 3 && rest.first == '--from' && !rest[1].empty? && rest.last == '--confirm'
    when 'reset'
      rest == ['--confirm'] || rest == ['--preview']
    else
      false
    end
  end

  def self.options?(args, allowed, required)
    return false unless args.length.odd?

    keys = args.drop(1).each_slice(2).map(&:first)
    keys.uniq == keys && (keys - allowed).empty? && (required - keys).empty?
  end

  def self.usage
    warn HELP
    64
  end
end
