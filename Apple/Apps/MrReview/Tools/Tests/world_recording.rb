# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'open3'
require 'tmpdir'

# A report can select only a test we know. The Swift test checks the report's
# version and consumes the recorded decisions before delivering them.
FILTERS = {
  'lostReply' => 'ReviewTestWorldTests/offlineCommentSyncsExactlyOnce',
  'interleaved' => 'ReviewTestWorldTestsHandoff/sharedVersionAndIndependentCopy',
  'duplicate' => 'ReviewTestWorldTestsHandoff/oneCopyThroughoutRetry',
  'lostRequest' => 'ReviewTestWorldTests/aLostRequestDoesNotReachTheMini',
  'cutReply' => 'ReviewTestWorldTests/anIncompleteSuccessCannotRetireTheSend',
  'missedUpdate' => 'ReviewTestWorldTests/pollingRecoversAMissedUpdate',
  'unchangedCatalog' => 'ReviewTestWorldTests/unchangedCatalogUsesOneConditionalRead'
}.freeze
TOOLS = File.expand_path('..', __dir__)
LIMIT = 256 * 1024

def invoke(filters, overrides, skip_build:)
  env = {
    'MR_REVIEW_WORLD_REPLAY' => nil, 'MR_REVIEW_WORLD_CONTROL' => nil,
    'MR_REVIEW_WORLD_CAPTURE' => nil, 'MR_REVIEW_RECORDINGS' => nil
  }.merge(overrides)
  args = ['swift', 'test', '--package-path', TOOLS, '--disable-automatic-resolution']
  args << '--skip-build' if skip_build
  filters.each { |filter| args.push('--filter', filter) }
  Open3.capture2e(env, *args)
end

def replay(file, skip_build: false)
  abort 'Expected a small recording file.' unless File.lstat(file).file? && File.size(file) <= LIMIT
  record = JSON.parse(File.binread(file, LIMIT))
  scenario = record.fetch('scenario')
  filter = FILTERS.fetch(scenario) { abort 'Unknown review scenario.' }
  log, status = invoke([filter], { 'MR_REVIEW_WORLD_REPLAY' => File.absolute_path(file) }, skip_build:)
  matched = "Matched Mr Review recording: #{scenario}"
  puts log unless skip_build
  unless status.exitstatus == (record.key?('failure') ? 1 : 0) && log.lines.map(&:chomp).include?(matched)
    abort "Failed to reproduce #{scenario}."
  end
  puts matched if skip_build
  record
end

def verify
  Dir.mktmpdir('review-recordings-') do |retrieved|
    Dir.mktmpdir('review-scene-') do |output|
      # Neither an empty filter nor a crash is a successful negative control.
      env = { 'MR_REVIEW_WORLD_CONTROL' => '1', 'MR_REVIEW_RECORDINGS' => output }
      _log, status = invoke(FILTERS.values, env, skip_build: true)
      abort 'Expected the recording controls to fail.' unless status.exitstatus == 1
      expected = FILTERS.keys.map { |key| "#{key}.json" }
      abort 'Unexpected recording output.' unless Dir.children(output).sort == expected.sort
      expected.each do |name|
        file = File.join(output, name)
        abort 'Invalid export.' unless File.lstat(file).file? && File.size(file) <= LIMIT
        FileUtils.cp(file, retrieved)
      end
    end

    # Only the downloaded bytes survive the child, its world, and its export directory.
    FILTERS.each_key do |scenario|
      reason = { 'lostReply' => 'check', 'unchangedCatalog' => 'check', 'missedUpdate' => 'thrown',
                 'interleaved' => 'thrown', 'duplicate' => 'check' }.fetch(scenario, 'assertion')
      file = File.join(retrieved, "#{scenario}.json")
      report = replay(file, skip_build: true)
      unless report['control'] && report['scenario'] == scenario && report.dig('failure', 'reason') == reason
        abort "The #{scenario} control failed before its deliberate error."
      end
      if scenario == 'duplicate'
        first = report.dig('failure', 'step')
        copies = report.dig('steps', first - 1, 'kind', 'check')
        repaired = report['steps'].drop(first).any? { |step| step.dig('kind', 'check', 'actual') == 1 && step['device'] == 'mac' }
        abort 'The duplicate was not detected before recovery.' unless copies['actual'] == 2 && copies['expected'] == 1 && repaired
      end
      next unless scenario == 'unchangedCatalog'

      check = report.dig('steps', report.dig('failure', 'step') - 1, 'kind', 'check')
      abort 'Missed the redundant catalog read.' unless check['expected'] == 1 && check['actual'] == 2
    end
    return unless ENV['MR_REVIEW_CAPTURE_CONTROL'] == 'true'

    destination = File.join(ENV.fetch('MR_REVIEW_RECORDINGS'), 'control')
    FileUtils.mkdir_p(File.dirname(destination), mode: 0o700)
    Dir.mkdir(destination, 0o700)
    FileUtils.cp(File.join(retrieved, 'lostReply.json'), destination)
  end
end

case ARGV
in ['verify'] then verify
in ['replay', file] then replay(file)
else abort 'Usage: ruby Apple/Apps/MrReview/Tools/Tests/world_recording.rb verify | replay <recording.json>'
end
