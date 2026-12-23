# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require_relative '../../../repository'
require_relative '../Sources/signing_preflight'

class SigningPreflightTest < Minitest::Test
  ROOT = Repository.root(__FILE__)
  PREFLIGHT = File.join(ROOT, 'Tools/InstallerKit/Signing/Sources/signing_preflight.rb')

  def setup
    @directory = Dir.mktmpdir('signing preflight ')
    @source = File.join(@directory, 'source')
    FileUtils.mkdir_p(File.join(@source, 'StuffApps.xcworkspace'))
    FileUtils.mkdir_p(File.join(@source, 'Apps', 'Stuff.xcodeproj'))
    FileUtils.mkdir_p(File.join(@source, 'Apple/Apps/Where/App'))
    FileUtils.mkdir_p(File.join(@source, 'fastlane'))
    %w[fastlane/Fastfile Gemfile].each do |path|
      File.write(File.join(@source, path), "abort 'untrusted source was loaded'")
    end
    fake_mise = File.join(@directory, 'mise')
    File.write(fake_mise, <<~'RUBY')
      #!/usr/bin/env ruby
      require 'json'

      if ARGV.include?('-showBuildSettings')
        project = ARGV.fetch(ARGV.index('-project') + 1)
        abort 'Where target missing from project' unless File.directory?(project)
        targets = ARGV.each_cons(2).filter_map { |argument, value| value if argument == '-target' }
        puts JSON.generate(targets.map do |name|
          identifier = ENV['FIXTURE_BUNDLE_ID'] || (name == 'Where' ? 'com.stuff.where.development' : "com.example.#{name}")
          identifier = ENV.fetch('READER_ID', 'com.stuff.mrreview') if name == 'MrReview'
          { target: name, buildSettings: {
            'FULL_PRODUCT_NAME' => name == targets.first ? "#{name}.app" : "#{name}.appex",
            'WHERE_AUDIENCE' => ENV.fetch('FIXTURE_AUDIENCE'),
            'PRODUCT_BUNDLE_IDENTIFIER' => identifier
          } }
        end)
      elsif ARGV.include?('-list')
        puts JSON.generate({ workspace: { schemes: [ENV.fetch('FIXTURE_SCHEME'), 'MrReview'] } })
      else
        abort 'unexpected command'
      end
    RUBY
    File.chmod(0o755, fake_mise)
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def test_nested_sources_must_be_real_directories
    path = 'Apple/Apps/Example'
    FileUtils.mkdir_p(File.join(@source, 'Apple'))
    refute InstallerSigningPreflight.source_available?(@source, path)
    FileUtils.mkdir_p(File.join(@source, path))
    assert InstallerSigningPreflight.source_available?(@source, path)
    File.symlink(File.join(@source, 'Apple'), File.join(@source, 'Linked'))
    ['Linked/Apps/Example', '../other', 'Apple//Example', '/absolute'].each do |invalid|
      assert_raises(ArgumentError) { InstallerSigningPreflight.source_available?(@source, invalid) }
    end
  end

  def test_probes_the_generated_project_and_workspace_without_signing
    stdout, stderr, status = preflight

    assert status.success?, stderr
    assert_match(/where: .*WhereShareExtension.*StuffApps\.xcworkspace \(Where Development\)/, stdout)
    refute_includes stdout, 'throw:'
  end

  def test_deployed_and_proposed_controllers_both_reject_invalid_reader_settings
    legacy = File.join(@directory, 'legacy')
    FileUtils.mkdir_p(File.join(legacy, '.github'))
    FileUtils.mkdir_p(File.join(legacy, 'Tools/InstallerKit'))
    reader = { id: 'mrreview', bundleIdentifier: 'com.stuff.mrreview', sourceDirectory: 'MrReview' }
    File.write(File.join(legacy, '.github/installer-apps.json'), JSON.generate([reader]))
    signing = { mrreview: { targets: [{ name: 'MrReview' }], required_settings: {} } }
    File.write(File.join(legacy, '.github/installer-signing-apps.json'), JSON.generate(signing))
    # The deployed workflow exposes a descriptor path and an Xcode query.
    File.write(File.join(legacy, 'Tools/InstallerKit/signing_workflow.rb'), <<~'RUBY')
      module InstallerSigning
        # Older controllers may provide their own target checks. They must not
        # replace the validator in the current unsigned preflight process.
        module Targets
          def self.identifiers(*); raise 'legacy validator ran'; end
        end
        class Workflow
          DESCRIPTORS = File.expand_path('../../.github/installer-signing-apps.json', __dir__)
          def initialize(*); end
          def build_options(source, _)
            { workspace: File.join(source, 'StuffApps.xcworkspace'), scheme: 'MrReview' }
          end
          def build_settings
            [{ 'target' => 'MrReview', 'buildSettings' => { 'FULL_PRODUCT_NAME' => 'MrReview.app', 'PRODUCT_BUNDLE_IDENTIFIER' => ENV.fetch('READER_ID') } }]
          end
        end
      end
    RUBY

    root = File.join(@source, 'Apple', 'Apps', 'MrReview')
    FileUtils.mkdir_p(File.join(root, 'Tools'))
    [ROOT, legacy].each do |controller|
      stdout, stderr, status = preflight(controller: controller)
      assert status.success?, stderr
      refute_includes stdout, 'mrreview:'
    end

    FileUtils.mkdir_p(File.join(root, 'App'))
    # Both controllers know MrReview. Only the proposed registry also knows
    # Where, so checking the app list catches running one controller twice.
    { ROOT => %w[mrreview where], legacy => %w[mrreview] }.each do |controller, apps|
      stdout, stderr, status = preflight({ 'READER_ID' => 'com.stuff.mrreview' }, controller: controller)
      assert status.success?, stderr
      assert_equal apps, stdout.lines.map { |line| line.partition(':').first }.sort
      assert_includes stdout, 'mrreview: MrReview in StuffApps.xcworkspace (MrReview)'

      _stdout, stderr, status = preflight({ 'READER_ID' => 'invalid' }, controller: controller)
      refute status.success?
      assert_includes stderr, 'mrreview/MrReview: expected an explicit bundle identifier'

      _stdout, stderr, status = preflight({ 'READER_ID' => 'com.example.different' }, controller: controller)
      refute status.success?
      assert_includes stderr, 'unexpected host bundle identifier'
    end
  end

  def test_missing_required_host_is_fatal_even_when_a_sibling_directory_exists
    FileUtils.mv(File.join(@source, 'Apple/Apps/Where/App'), File.join(@source, 'Apple/Apps/Where/Where'))
    _stdout, stderr, status = preflight
    refute status.success?
    assert_includes stderr, 'missing required app source directory Apple/Apps/Where/App'
  end

  def test_rejects_an_unresolved_project_or_archive_scheme
    _stdout, stderr, status = preflight(scheme: 'Wrong Scheme')
    refute status.success?
    assert_includes stderr, 'scheme Where Development is missing'

    # The root package project can exist even when the app project is missing.
    FileUtils.mv(File.join(@source, 'Apps', 'Stuff.xcodeproj'), @source)
    _stdout, stderr, status = preflight
    refute status.success?
    assert_includes stderr, 'Where target missing from project'
  end

  def test_rejects_signing_inputs_that_would_fail_before_match
    _stdout, stderr, status = preflight({ 'FIXTURE_AUDIENCE' => 'production' })
    refute status.success?
    assert_includes stderr, 'unexpected WHERE_AUDIENCE'

    _stdout, stderr, status = preflight({ 'FIXTURE_BUNDLE_ID' => 'com.example.duplicate' })
    refute status.success?
    assert_includes stderr, 'targets must have distinct bundle identifiers'
  end

  private

  def preflight(overrides = {}, scheme: 'Where Development', controller: ROOT)
    environment = {
      'PATH' => "#{@directory}:#{ENV.fetch('PATH')}",
      'FIXTURE_SCHEME' => scheme,
      'FIXTURE_AUDIENCE' => 'development'
    }.merge(overrides)
    Open3.capture3(environment, RbConfig.ruby, PREFLIGHT, controller, @source)
  end
end
