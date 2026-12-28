# frozen_string_literal: true

# Run inside the frozen bundle. Exercise the real Fastfile, build_app's Match
# integration and Gym's plist writer without a keychain, network or build.
require 'fastlane'
require 'gym'
require 'match/utils'
require 'fastlane/actions/build_app'
require 'fastlane/actions/sync_code_signing'
require 'json'
require 'fileutils'

class Gym::Manager
  def work(values)
    raise 'Gym replaced the export plist' unless values[:export_options].is_a?(String)

    nil
  end
end

class TestFastfile < Fastlane::FastFile
  # FastFile normally sends unknown methods to real actions, including Match.
  def method_missing(name, ...)
    raise NoMethodError, "Unexpected Fastlane action: #{name}"
  end

  def record(action, values)
    File.open(ENV.fetch('EVENTS'), 'a') { |file| file.puts(JSON.generate([action, values])) }
    raise "#{action} failed" if ENV['FAIL'] == action
  end

  def register_devices(**options)
    record('register', options)
  end

  def match(**options)
    record('match', options)
    if ENV['FAIL'] == 'competing export'
      directory = File.join(ENV.fetch('FIXTURE'), 'output/export')
      FileUtils.mkdir_p(directory)
      File.write(File.join(directory, 'Where.ipa'), 'earlier export')
    end
    options.fetch(:app_identifier).each do |bundle|
      key = Match::Utils.environment_variable_name_profile_path(
        app_identifier: bundle, type: options.fetch(:type), platform: options.fetch(:platform)
      )
      ENV[key] = File.join(ENV.fetch('FIXTURE'), "#{bundle}.mobileprovision")
    end
    Fastlane::Actions.lane_context[Fastlane::Actions::SharedValues::MATCH_PROVISIONING_PROFILE_MAPPING] =
      { options.fetch(:app_identifier).first => 'match AdHoc wrong-profile' }
  end

  def build_app(**options)
    record('build', options)
    Fastlane::Actions::BuildAppAction.run(options)
    config = FastlaneCore::Configuration.create(Gym::Options.available_options, options)
    Gym.instance_variable_set(:@config, config)
    Gym::DetectValues.ensure_export_options_is_hash
    content = Gym::PackageCommandGeneratorXcode7.send(:config_content)
    record('export', CFPropertyList.native_types(CFPropertyList::List.new(data: content).value))
    return if ENV['FAIL'] == 'missing IPA'

    FileUtils.mkdir_p(options.fetch(:output_directory))
    File.write(File.join(options.fetch(:output_directory), options.fetch(:output_name)), 'ipa')
  end
end

file = TestFastfile.new('fastlane/Fastfile')
ENV['PATH'] = "#{ENV.fetch('FIXTURE')}:#{ENV.fetch('PATH')}"
file.runner.execute(ARGV.fetch(0).to_sym, nil, JSON.parse(ARGV.fetch(1), symbolize_names: true))
