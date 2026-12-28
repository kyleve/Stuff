# frozen_string_literal: true

require 'json'
require 'open3'
require 'tmpdir'
require_relative '../../../../../Tools/repository'

# Exercise the operator command without installing anything into the test
# account. command_test.rb runs the same service binary and signal path.
root = Repository.root(__FILE__)
wrapper = File.join(root, 'mr-review')

def generate(env, *args)
  xml, errors, result = Open3.capture3(env, *args)
  raise "Generation failed: #{errors}" unless result.success?

  data, _, result = Open3.capture3('/usr/bin/plutil', '-convert', 'json', '-o', '-', '-', stdin_data: xml)
  raise 'Invalid LaunchAgent property list' unless result.success?

  JSON.parse(data)
end

Dir.mktmpdir('review & data') do |directory|
  checkout, first, second, images = %w[checkout first second images].map { |name| File.join(directory, name) }
  [checkout, first, second, images].each { |path| Dir.mkdir(path) }
  # The first directory supplies gh. The second has node and another gh.
  # Neither tool needs to run while generating a job.
  File.symlink('/usr/bin/true', File.join(first, 'gh'))
  File.symlink('/usr/bin/true', File.join(second, 'node'))
  File.symlink('/usr/bin/false', File.join(second, 'gh'))
  File.symlink('/usr/bin/true', File.join(images, 'git-lfs'))
  env = {
    'PATH' => "#{checkout}:#{first}/:#{second}:#{images}:#{ENV.fetch('PATH')}",
    'MR_REVIEW_HOME' => "#{checkout}-state",
    'MR_REVIEW_LEGACY_VOLUME' => '11223344-1234-1234-1234-112233445566:12345',
    'MR_REVIEW_CODEX' => '/usr/bin/true',
    'CODEX_HOME' => '/trusted tools/chat',
    'CODEX_THREAD_ID' => 'private-conversation',
    'GH_TOKEN' => 'private-token'
  }
  command = [wrapper, '--checkout', checkout, 'launch-agent']
  options = ['--port', '8991', '--tailscale', 'mini.example.ts.net',
             '--socket', '/private/var/run/example/api.sock', '--acp', '/usr/bin/true']
  remote = generate(env, *command, *options)
  raise 'Unexpected label' unless remote['Label'] == 'com.stuff.mrreview.service'
  raise 'Untrusted working directory' unless remote['WorkingDirectory'] == File.realpath(root)

  binary = File.realpath(File.join(root, 'Apple/Apps/MrReview/Tools/.build/debug/mr-review'))
  expected = [binary, File.realpath(checkout), 'serve', *options]
  raise 'Changed command arguments' unless remote['ProgramArguments'] == expected

  paths = remote.fetch('EnvironmentVariables')
  raise 'Retained unrelated search directory' if paths['PATH'].split(':').include?(checkout)
  raise 'Changed tool priority' unless paths['PATH'].split(':').first(3) == ["#{first}/", second, images]
  raise 'Lost storage selection' unless paths['MR_REVIEW_HOME'] == env['MR_REVIEW_HOME']
  raise 'Lost volume mapping' unless paths['MR_REVIEW_LEGACY_VOLUME'] == env['MR_REVIEW_LEGACY_VOLUME']
  raise 'Lost agent configuration' unless paths['MR_REVIEW_CODEX'] == env['MR_REVIEW_CODEX'] &&
                                          paths['CODEX_HOME'] == env['CODEX_HOME'] &&
                                          paths['MR_REVIEW_CODEX_WRAPPER'] == File.join(root, 'Apple/Apps/MrReview/Tools/ACP/review-codex')
  raise 'Captured caller secrets' if remote.to_s.match?(/private-token|private-conversation/)
  raise 'Unbounded restart rate' unless remote['ThrottleInterval'] >= 60
  raise 'Unexpected restart policy' unless remote['KeepAlive'] == { 'SuccessfulExit' => false }

  local = generate(env, *command)
  raise 'Local job enabled extra services' unless local['ProgramArguments'] == expected.take(3)
  raise 'Local job retained agent settings' if local.fetch('EnvironmentVariables').keys.any? { |key| key.include?('CODEX') }

  [['--socket', '/tmp/alone'], ['pair'], ['--write'], ['--port', '1']].each do |args|
    output, _, result = Open3.capture3(env, *command, *args)
    raise 'Generated an invalid service command' if result.success? || !output.empty?
  end

  output, _, result = Open3.capture3(env.merge('MR_REVIEW_HOME' => 'relative'), *command)
  raise 'Stored a relative private path' if result.success? || !output.empty?

  ['00000000-0000-0000-0000-000000000000:1', '11223344-1234-1234-1234-112233445566:2147483648'].each do |invalid|
    output, _, result = Open3.capture3(env.merge('MR_REVIEW_LEGACY_VOLUME' => invalid), *command)
    raise 'Stored an invalid legacy volume' if result.success? || !output.empty?
  end

  decoy = File.join(checkout, 'decoy')
  File.write(decoy, "#!/bin/sh\nexit 1\n")
  File.chmod(0o755, decoy)
  File.unlink(File.join(images, 'git-lfs'))
  File.symlink(decoy, File.join(images, 'git-lfs'))
  output, _, result = Open3.capture3(env, *command)
  raise 'Retained checkout LFS helper' if result.success? || !output.empty?

  File.unlink(File.join(images, 'git-lfs'))
  File.unlink(File.join(first, 'gh'))
  File.symlink(decoy, File.join(first, 'gh'))
  output, _, result = Open3.capture3(env, *command)
  raise 'Retained checkout executable through a symlink' if result.success? || !output.empty?
end

puts 'Mr Review LaunchAgent generation checks passed.'
