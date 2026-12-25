# frozen_string_literal: true

require 'json'
require 'open3'

module MrReviewLaunchAgent
  # launchd does not run the operator's shell. Preserve only the explicit tool
  # and storage paths the foreground service needs. In particular, never write
  # the caller's credentials or originating chat into a persistent plist.
  def self.print_job(binary, root, checkout, args)
    root = File.realpath(root)
    checkout = File.realpath(checkout)
    keys = %w[MR_REVIEW_HOME PLAYWRIGHT_BROWSERS_PATH GH_CONFIG_DIR]
    if args.include?('--acp')
      keys.concat(%w[CODEX_HOME MR_REVIEW_CODEX MR_REVIEW_CODEX_WRAPPER])
      abort 'Put Codex on PATH before generating an agent with --acp.' unless ENV['MR_REVIEW_CODEX']
    end
    environment = ENV.to_h.slice(*keys)
    paths = ENV.fetch('PATH').split(File::PATH_SEPARATOR, -1)
    if paths.empty? || (paths + environment.values).any? { |path| !path.start_with?('/') }
      abort 'Use only absolute tool and storage paths for the LaunchAgent.'
    end
    if (legacy = ENV['MR_REVIEW_LEGACY_VOLUME'])
      volume, _, device = legacy.partition(':')
      unless volume.match?(/\A[0-9A-F]{8}-(?:[0-9A-F]{4}-){3}[0-9A-F]{12}\z/) &&
             volume != '00000000-0000-0000-0000-000000000000' &&
             device.match?(/\A[1-9]\d{0,9}\z/) && device.to_i <= 2**31 - 1
        abort 'Invalid legacy volume identity.'
      end

      environment['MR_REVIEW_LEGACY_VOLUME'] = legacy
    end
    # Retaining the whole interactive PATH would keep transient shell and
    # workspace directories in the search path after logout. The renderer
    # needs node. GitHub review uses gh and optional LFS image reads use
    # git-lfs. Codex has an explicit path.
    tools = {}
    %w[node gh git-lfs].each do |name|
      dir = paths.find do |candidate|
        file = File.join(candidate, name)
        File.file?(file) && File.executable?(file)
      end
      tools[name] = dir if dir
    end
    # One directory may contain several tools. Reordering by tool name can
    # silently select a different gh from the one used in the foreground.
    selected = paths & tools.values
    if checkout != root
      executables = tools.map { |name, dir| File.join(dir, name) }
      trusted = selected + executables + environment.values_at('MR_REVIEW_CODEX', 'MR_REVIEW_CODEX_WRAPPER').compact
      trusted << args.fetch(args.index('--acp') + 1) if args.include?('--acp')
      trusted.each do |path|
        resolved = File.realpath(path)
        if resolved == checkout || resolved.start_with?(checkout + '/')
          abort 'Keep LaunchAgent tools outside the separate data checkout.'
        end
      end
    end
    environment['PATH'] = (selected + %w[/usr/bin /bin /usr/sbin /sbin]).uniq.join(File::PATH_SEPARATOR)

    job = {
      'Label' => 'com.stuff.mrreview.service',
      'ProgramArguments' => [File.realpath(binary), checkout, *args],
      'WorkingDirectory' => root,
      'EnvironmentVariables' => environment,
      'RunAtLoad' => true,
      'KeepAlive' => { 'SuccessfulExit' => false },
      'ThrottleInterval' => 60,
      'ExitTimeOut' => 30
    }
    xml, _, status = Open3.capture3('/usr/bin/plutil', '-convert', 'xml1', '-o', '-', '-',
                                    stdin_data: JSON.generate(job))
    abort 'Could not encode the LaunchAgent.' unless status.success?

    puts xml
    0
  rescue SystemCallError
    abort 'Check the trusted installation, checkout and tool paths before creating the LaunchAgent.'
  end
end
