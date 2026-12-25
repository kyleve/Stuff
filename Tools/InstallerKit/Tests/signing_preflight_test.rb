# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require_relative '../../repository'
require_relative '../Sources/signing_preflight'

class SigningPreflightTest < Minitest::Test
  ROOT = Repository.root(__FILE__)
  PREFLIGHT = File.join(ROOT, 'Tools/InstallerKit/Sources/signing_preflight.rb')

  def setup
    @directory = Dir.mktmpdir('signing preflight ')
    @source = File.join(@directory, 'source')
    FileUtils.mkdir_p(File.join(@source, 'StuffApps.xcworkspace'))
    FileUtils.mkdir_p(File.join(@source, 'Apps', 'Stuff.xcodeproj'))
    fake_mise = File.join(@directory, 'mise')
    File.write(fake_mise, <<~'RUBY')
      #!/usr/bin/env ruby
      require 'json'

      if ARGV.include?('-showBuildSettings')
        project = ARGV.fetch(ARGV.index('-project') + 1)
        abort 'Where target missing from project' unless File.directory?(project)
        targets = ARGV.each_cons(2).filter_map { |argument, value| value if argument == '-target' }
        puts JSON.generate(targets.map do |name|
          identifier = ENV['FIXTURE_BUNDLE_ID'] || "com.example.#{name}"
          identifier = ENV.fetch('READER_ID', identifier) if name == 'MrReview'
          { target: name, buildSettings: {
            'WHERE_AUDIENCE' => ENV.fetch('FIXTURE_AUDIENCE'),
            'PRODUCT_BUNDLE_IDENTIFIER' => identifier
          } }
        end)
      elsif ARGV.include?('-list')
        puts JSON.generate({ workspace: { schemes: [ENV.fetch('FIXTURE_SCHEME')] } })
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
    FileUtils.ln_s(File.join(ROOT, 'Tools'), File.join(legacy, 'Tools'))
    apps = JSON.parse(File.read(File.join(ROOT, '.github/installer-apps.json')))
    reader = apps.find { |app| app['id'] == 'mrreview' }
    registry = File.join(legacy, '.github/installer-apps.json')
    reader['sourceDirectory'] = 'MrReview'
    File.write(registry, JSON.generate(apps))

    root = File.join(@source, 'Apple', 'Apps', 'MrReview')
    FileUtils.mkdir_p(File.join(root, 'Tools'))
    [ROOT, legacy].each do |controller|
      stdout, stderr, status = preflight(controller: controller)
      assert status.success?, stderr
      refute_includes stdout, 'mrreview:'
    end

    FileUtils.mkdir_p(File.join(root, 'App'))
    [ROOT, legacy].each do |controller|
      _stdout, stderr, status = preflight({ 'READER_ID' => 'invalid' }, controller: controller)
      refute status.success?
      assert_includes stderr, 'mrreview/MrReview: expected an explicit bundle identifier'
    end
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
