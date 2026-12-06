# frozen_string_literal: true

# Keep help usable before Xcode setup. Run SwiftPM only against the trusted
# installation, even when the operator supplies a different data checkout.
module MrReviewLauncher
  HELP = <<~HELP
    Usage: ./mr-review [--checkout ABSOLUTE_PATH] COMMAND

    serve [--port PORT]              Serve all plans over HTTPS on 127.0.0.1 (default 8787)
    status                           Show local readiness and registration
    pair [--plan SERIES]             Issue a secret pairing code for all plans or just one
    grants                           List paired grant IDs
    revoke ID                        Revoke a device grant
    list                             Print the plan inventory as JSON
    read SERIES                      Print a plan and its input inventory as JSON
    link Plans/SERIES/PAGE.md [--section ANCHOR]
                                     Print a verified Mr Review destination
    reset --confirm                  Erase identity, grants, links and cursors while stopped

    SERIES is the plan directory name. Run serve before pairing. Paste the
    pairing code into the trusted app. Treat it as a password. Never post it.
    Stop with Ctrl-C. See MrReview/Tools/README.md for installation and recovery.
  HELP

  def self.run(args, root, tools)
    return puts(HELP) || 0 if [%w[-h], %w[--help], %w[help]].include?(args)

    checkout = root
    if args.first == '--checkout'
      args = args.drop(1)
      checkout = args.shift
      return usage unless checkout&.start_with?('/')
    end
    return usage unless valid?(args)

    scratch = File.join(tools, '.build')
    build = ['swift', 'build', '--package-path', tools,
             '--disable-automatic-resolution', '--product', 'mr-review']
    Dir.chdir(root)
    return 1 unless system(*build, out: $stderr)

    exec(File.join(scratch, 'debug', 'mr-review'), checkout, *args)
  end

  def self.valid?(args)
    command, *rest = args
    case command
    when 'serve'
      rest.empty? || (rest.length == 2 && rest[0] == '--port' && rest[1].match?(/\A[1-9]\d{0,4}\z/) &&
        (1024..65_535).cover?(rest[1].to_i))
    when 'pair'
      rest.empty? || (rest.length == 2 && rest.first == '--plan' && !rest.last.empty?)
    when 'status', 'list', 'grants'
      rest.empty?
    when 'read', 'revoke'
      rest.length == 1 && !rest.first.empty?
    when 'link'
      [1, 3].include?(rest.length) && (rest.length == 1 || rest[1] == '--section')
    when 'reset'
      rest == ['--confirm']
    else
      false
    end
  end

  def self.usage
    warn HELP
    64
  end
end
