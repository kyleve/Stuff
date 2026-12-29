# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'shellwords'
require 'tmpdir'
require_relative '../checkout'

class SigningWorkflowTest < Minitest::Test
  ROOT = Repository.root(__FILE__)
  WHERE_IDS = %w[com.stuff.where.development com.stuff.where.development.widgets com.stuff.where.development.share].freeze

  def setup
    @source = File.realpath(Dir.mktmpdir('source ü '))
    @output = path('output')
    %w[Apps/Stuff.xcodeproj StuffApps.xcworkspace Apple/Apps/MrReview/App Throw fastlane Tools/InstallerKit].each do |dir|
      FileUtils.mkdir_p(path(dir))
    end
    %w[xcode mise security].each do |tool|
      FileUtils.cp(File.join(__dir__, 'support/signing_tools.py'), path(tool))
      File.chmod(0o755, path(tool))
    end
    # A regular package on PYTHONPATH can shadow the controller’s Tools namespace.
    File.write(path('Tools/__init__.py'), 'raise RuntimeError("loaded caller package")')
    # The selected source contributes project files only.
    %w[Gemfile fastlane/Fastfile Tools/InstallerKit/signing_project.py].each do |file|
      File.write(path(file), 'abort "used source controller"')
    end
    FileUtils.mkdir_p(path('.installerkit'))
    File.write(path('.installerkit/apps.json'), '[]')
    %w[Where Throw MrReview].each do |product|
      settings = path("Apple/Apps/#{product}/.installerkit")
      FileUtils.mkdir_p(settings)
      %w[app.json signing.json].each { |file| File.write(File.join(settings, file), '{}') }
    end
    File.write(path('key.json'), JSON.generate(key_id: 'key', issuer_id: 'issuer', key: 'fixture'))
    @env = {
      'BUNDLE_GEMFILE' => File.join(ROOT, 'Gemfile'), 'BUNDLE_PATH' => File.join(ROOT, 'vendor/bundle'),
      'BUNDLE_FROZEN' => 'true', 'FASTLANE_SKIP_UPDATE_CHECK' => '1', 'FASTLANE_OPT_OUT_USAGE' => '1',
      'CI' => nil, 'CIRCLECI' => nil, 'MATCH_PASSWORD' => 'fixture', 'TUIST_DEVELOPMENT_TEAM' => 'TESTTEAM01',
      'INSTALLER_API_KEY_PATH' => path('key.json'), 'TUIST_WHERE_ADHOC_APP_PROFILE' => 'stale',
      'INSTALLER_SIGNING_PYTHON' => 'python3', 'PYTHONPATH' => @source,
      'FIXTURE' => @source, 'EVENTS' => path('events'), 'FAIL' => nil, 'AUDIENCE' => nil
    }
  end

  def teardown
    FileUtils.remove_entry(@source)
  end

  def test_archive_preserves_requested_ids_and_gym_export_settings
    @env.merge!('INSTALLER_CHANNEL' => 'pr-42', 'INSTALLER_FEED_URL' => 'https://example.com/a?x=one&y=two')
    run_lane('archive')
    assert_equal %w[match build export], @events.keys
    match = @events.fetch('match')
    assert_equal WHERE_IDS.sort, match.fetch('app_identifier').sort
    assert_equal false, match.fetch('skip_provisioning_profiles')
    assert_equal true, match.fetch('readonly')
    assert_equal false, match.fetch('renew_expired_certs')
    refute match.key?('api_key_path')
    assert_equal({}, generations.first)
    assert_equal 2, generations.length
    build = @events.fetch('build')
    assert_equal path('StuffApps.xcworkspace'), build.fetch('workspace')
    assert_equal 'Where Development', build.fetch('scheme')
    assert_equal 'Debug', build.fetch('configuration')
    args = Shellwords.split(build.fetch('xcargs'))
    %w[SWIFT_OPTIMIZATION_LEVEL=-O GCC_OPTIMIZATION_LEVEL=s INSTALLER_APP_ID=where INSTALLER_CHANNEL=pr-42].each do |arg|
      assert_includes args, arg
    end
    assert_includes args, "INSTALLER_FEED_URL=#{@env.fetch('INSTALLER_FEED_URL')}"
    assert File.file?(path('output/export/Where.ipa'))
    refute File.exist?(build.fetch('export_options'))
    export = @events.fetch('export')
    assert_equal 'ad-hoc', export.fetch('method')
    assert_equal 'Development', export.fetch('iCloudContainerEnvironment')
    assert_equal false, export.fetch('manageAppVersionAndBuildNumber')
    assert_equal WHERE_IDS.zip(generations.last.values_at('Where', 'WhereWidgets', 'WhereShareExtension')).to_h,
                 export.fetch('provisioningProfiles')
  end

  def test_single_target_apps_use_their_registered_product_and_stamp
    { 'throw' => 'Throw', 'mrreview' => 'MrReview' }.each do |id, product|
      run_lane('archive', app: id, output: path("export-#{id}"))
      build = @events.fetch('build')
      assert_equal product, build.fetch('scheme')
      assert_equal "#{product}.ipa", build.fetch('output_name')
      assert_equal path("export-#{id}/#{product}.xcarchive"), build.fetch('archive_path')
      assert_includes Shellwords.split(build.fetch('xcargs')), "INSTALLER_APP_ID=#{id}"
      refute @events.fetch('export').key?('iCloudContainerEnvironment')
    end
  end

  def test_ci_uses_the_owned_keychain_and_never_renews_or_maintains
    @env.merge!('CIRCLECI' => 'true', 'INSTALLER_SIGNING_DIR' => @source)
    report = run_lane('archive', failure: 'Temporary signing state is missing')
    refute_includes report, './signing refresh'
    assert_empty @events
    File.write(path('owned-by-installer-signing'), '')
    File.write(path('keychain-password'), 'fixture')
    run_lane('archive')
    match = @events.fetch('match')
    assert_equal true, match.fetch('readonly')
    assert_equal false, match.fetch('renew_expired_certs')
    assert_equal path('signing.keychain-db'), match.fetch('keychain_name')
    assert_equal path('repository-key'), match.fetch('git_private_key')
    %w[refresh register_install_device].each do |lane|
      run_lane(lane, failure: 'local only')
      assert_empty @events
    end
  end

  def test_local_registration_and_refresh_renew_all_requested_profiles
    %w[refresh register_install_device].each do |lane|
      run_lane(lane)
      assert_equal(lane == 'refresh' ? %w[match] : %w[register match], @events.keys)
      match = @events.fetch('match')
      assert_equal false, match.fetch('readonly')
      assert_equal true, match.fetch('force')
      assert_equal false, match.fetch('skip_provisioning_profiles')
      assert_equal true, match.fetch('renew_expired_certs')
      assert_equal path('key.json'), match.fetch('api_key_path')
      assert_equal WHERE_IDS.sort, match.fetch('app_identifier').sort
    end
    assert_equal({ 'Phone' => 'fixture-udid' }, @events.fetch('register').fetch('devices'))
  end

  def test_malformed_api_key_is_not_quoted_in_an_error
    File.write(path('key.json'), '{"key":private-sentinel,}')
    report = run_lane('refresh', failure: 'Invalid Team API-key JSON')
    refute_includes report, 'private-sentinel'
    assert_empty @events
  end

  def test_failed_resolution_or_registration_stops_before_refresh
    # Only the selected interpreter sees this invalid audience. A PATH lookup would sign.
    python = path('controller python')
    File.write(python, "#!/bin/bash\nexport AUDIENCE=production\nexec python3 \"$@\"\n")
    File.chmod(0o755, python)
    @env['INSTALLER_SIGNING_PYTHON'] = python
    run_lane('register_install_device', failure: 'WHERE_AUDIENCE')
    assert_empty @events
    @env.merge!('INSTALLER_SIGNING_PYTHON' => 'python3', 'FAIL' => 'register')
    run_lane('register_install_device', failure: 'register failed')
    assert_equal ['register'], @events.keys
  end

  def test_failed_match_and_wrong_profile_stop_before_build
    @env['FAIL'] = 'match'
    run_lane('archive', failure: './signing refresh --app where')
    assert_equal ['match'], @events.keys
    @env['FAIL'] = 'profile'
    run_lane('archive', failure: 'profile does not match the requested bundle')
    assert_equal ['match'], @events.keys
    assert_equal 1, generations.size
    @env['FAIL'] = 'override'
    report = run_lane('archive', failure: 'WhereWidgets: unexpected PROVISIONING_PROFILE_SPECIFIER')
    refute_includes report, './signing refresh'
    assert_equal ['match'], @events.keys
    assert_equal 2, generations.size
    refute File.exist?(@output)
  end

  def test_another_export_claimed_the_destination_during_match
    @env['FAIL'] = 'competing export'
    run_lane('archive', failure: 'Output directory already exists')
    assert_equal ['match'], @events.keys
    assert_equal 'earlier export', File.read(path('output/export/Where.ipa'))
  end

  def test_failed_export_keeps_diagnostics_and_removes_the_temporary_plist
    @env['FAIL'] = 'build'
    run_lane('archive', failure: 'build failed')
    assert File.directory?(@output)
    refute File.exist?(@events.fetch('build').fetch('export_options'))
    @env['FAIL'] = 'missing IPA'
    run_lane('archive', output: path('retry'), failure: 'did not export the expected IPA')
  end

  private

  def path(name)
    File.join(@source, name)
  end

  def generations
    File.readlines(path('generations')).map { |line| JSON.parse(line) }
  end

  def run_lane(lane, app: 'where', output: @output, failure: nil)
    File.write(path('events'), '')
    File.write(path('generations'), '')
    options = { app: app, source: @source, output: output, name: 'Phone', udid: 'fixture-udid', controller: @source }
    report, status = Open3.capture2e(
      @env, 'mise', 'exec', '--', 'bundle', 'exec', 'ruby', File.join(__dir__, 'support/fastlane_actions.rb'),
      lane, JSON.generate(options), chdir: ROOT
    )
    assert_equal failure.nil?, status.success?, report
    assert_includes report, failure if failure
    calls = File.readlines(path('events')).map { |line| JSON.parse(line) }
    @events = calls.to_h
    assert_equal calls.size, @events.size, 'A Fastlane action ran twice'
    report
  end
end
