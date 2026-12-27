# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'open3'
require 'shellwords'
require 'tmpdir'

# Fastlane supplies the actions. Only the Fastfile can supply the controller.
class StuffSigning
  STORE = 'git@github.com:kyleve/Stuff-Signing.git'

  def initialize(controller:, actions:, options:)
    @actions = actions
    @options = options
    @app = option(:app)
    @controller = controller
    @source = File.realpath(option(:source))
  end

  def refresh
    maintenance!
    renew(resolve)
  end

  def register_device
    maintenance!
    identifiers = resolve
    @actions.register_devices(devices: { option(:name) => option(:udid) },
                              api_key_path: ENV.fetch('INSTALLER_API_KEY_PATH'),
                              team_id: ENV.fetch('TUIST_DEVELOPMENT_TEAM'))
    renew(identifiers)
  end

  def archive
    output = File.expand_path(option(:output))
    raise 'Output directory already exists' if File.exist?(output) || File.symlink?(output)

    identifiers = resolve
    read_profiles(identifiers)
    requests = identifiers.transform_values do |bundle|
      { bundle: bundle, path: ENV.fetch("sigh_#{bundle}_adhoc_profile-path") }
    end
    Dir.mktmpdir('installer-export-') do |directory|
      plan = project('prepare', '--directory', directory, input: JSON.generate(requests))
      build = build_options(output, plan)
      FileUtils.mkdir_p(output)
      @actions.build_app(**build)
      ipa = File.join(build.fetch(:output_directory), build.fetch(:output_name))
      raise 'Xcode did not export the expected IPA' unless File.file?(ipa)
    end
  end

  private

  def option(key)
    @options.fetch(key) { @options.fetch(key.to_s) }
  end

  def resolve
    raise 'Set MATCH_PASSWORD to the signing repository encryption password' if ENV.fetch('MATCH_PASSWORD', '').empty?

    project('resolve')
  end

  def project(command, *arguments, input: '')
    result, status = Open3.capture2(
      'python3', '-B', '-m', 'Tools.InstallerKit.signing_project', command,
      '--source', @source, '--app', @app, *arguments, chdir: @controller, stdin_data: input
    )
    raise SystemExit, (status.exitstatus || 1) unless status.success?

    JSON.parse(result)
  end

  def renew(identifiers)
    @actions.match(**match_options(identifiers.values, readonly: false), force: true)
  end

  def read_profiles(identifiers)
    @actions.match(**match_options(identifiers.values, readonly: true))
  rescue StandardError
    raise "Could not read signing assets. Run ./signing refresh --app #{@app} locally to repair missing or expired assets.", cause: nil
  end

  def maintenance!
    raise 'Signing maintenance is local only' if ENV['CI'] || ENV['CIRCLECI']
    raise 'Set INSTALLER_API_KEY_PATH to a local Team API-key JSON file' unless File.file?(ENV.fetch('INSTALLER_API_KEY_PATH', ''))
    key = JSON.parse(File.read(ENV.fetch('INSTALLER_API_KEY_PATH')))
    raise 'The Team API-key JSON needs key_id, issuer_id, and key' unless key.is_a?(Hash) && %w[key_id issuer_id key].all? { |field| key[field].is_a?(String) && !key[field].empty? }
  end

  def match_options(identifiers, readonly:)
    options = { type: 'adhoc', platform: 'ios', app_identifier: identifiers, team_id: ENV.fetch('TUIST_DEVELOPMENT_TEAM'),
                git_url: STORE, git_branch: 'main', readonly: readonly,
                renew_expired_certs: !readonly, clone_branch_directly: true }
    options[:api_key_path] = ENV.fetch('INSTALLER_API_KEY_PATH') unless readonly
    if ENV['CIRCLECI']
      state = ENV.fetch('INSTALLER_SIGNING_DIR')
      raise 'Temporary signing state is missing' unless File.file?(File.join(state, 'owned-by-installer-signing'))
      options.merge!(keychain_name: File.join(state, 'signing.keychain-db'),
                     keychain_password: File.read(File.join(state, 'keychain-password')),
                     git_private_key: File.join(state, 'repository-key'))
    end
    options
  end

  def build_options(output, plan)
    arguments = ['SWIFT_OPTIMIZATION_LEVEL=-O', 'GCC_OPTIMIZATION_LEVEL=s', "INSTALLER_APP_ID=#{@app}"]
    %w[INSTALLER_REPOSITORY_URL INSTALLER_CHANNEL INSTALLER_RUN INSTALLER_ATTEMPT INSTALLER_FEED_URL].each do |key|
      arguments << "#{key}=#{ENV.fetch(key)}" if ENV[key] && !ENV[key].empty?
    end
    {
      workspace: plan.fetch('workspace'), scheme: plan.fetch('scheme'),
      configuration: plan.fetch('configuration'), destination: 'generic/platform=iOS',
      archive_path: File.join(output, "#{plan.fetch('product')}.xcarchive"),
      derived_data_path: File.join(output, 'DerivedData'), output_directory: File.join(output, 'export'),
      output_name: "#{plan.fetch('product')}.ipa", buildlog_path: File.join(output, 'logs'),
      # Gym 2.241.1 rejects release-testing. Xcode still accepts this alias.
      export_method: 'ad-hoc', skip_profile_detection: true, xcodebuild_formatter: '',
      xcargs: arguments.shelljoin,
      # A plist path prevents build_app from replacing validated UUIDs with Match names.
      export_options: plan.fetch('export_options')
    }
  end
end
