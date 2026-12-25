# frozen_string_literal: true

require_relative '../../../../Tools/repository'
require_relative 'Tests/world_checks'

# The service exercises the real Apple transport against a disposable checkout.
# Keep local affected runs and the required Mac job on the same package pins.
Dir.chdir(Repository.root(__FILE__))
system('npx', '--no-install', 'playwright', 'install', '--only-shell', 'chromium', exception: true)
# Chromium startup can push a cold Swift grammar past its per-line deadline
# on the Mac runner. Run the two files separately and keep the worker limits.
system('node', '--test', '--test-concurrency=1',
       'Apple/Apps/MrReview/Tools/Render/render.test.mjs', 'Apple/Apps/MrReview/Tools/Render/syntax.test.mjs', exception: true)
system('swift', 'test', '--package-path', 'Apple/Apps/MrReview/API', exception: true)
system('swift', 'test', '--package-path', 'Apple/Apps/MrReview/Portable', '--disable-automatic-resolution', exception: true)

# The syntax worker has a three-second request deadline. On small runners,
# concurrent Git tests can stall even a warm worker.
# The CI dependency scanner treats words in %w lists as repository inputs.
# Here 'test' is a Swift subcommand, independent of the repository test wrapper.
tools = ['swift', 'test', '--package-path', 'Apple/Apps/MrReview/Tools', '--disable-automatic-resolution']
live_syntax = 'SyntaxRendererTests|pullSyntax|progressSyntax'
# Two worlds stalled during setup alongside the Git-heavy tests on the Mac
# runner. Run them separately to reduce contention. Keep the worlds parallel
# with each other so they still exercise isolation.
world_tests = 'ReviewTestWorldTests'
# The Mac job collects test-output-host on failure. Keep reports outside
# the disposable checkout so a later step can retrieve them after teardown.
if ENV['GITHUB_ACTIONS'] == 'true'
  ENV['MR_REVIEW_RECORDINGS'] ||= File.expand_path('test-output-host/mr-review')
end
system(*tools, '--skip', "#{live_syntax}|#{world_tests}", exception: true)
WorldChecks.run(tools, world_tests)
system(*tools, '--skip-build', '--filter', live_syntax, '--no-parallel', exception: true)
system('ruby', 'Apple/Apps/MrReview/Tools/Tests/world_recording.rb', 'verify', exception: true)

system('python3', '-I', 'Apple/Apps/MrReview/Tools/ACP/test.py', exception: true)
system('python3', '-I', '-m', 'unittest', 'discover', '-s', 'Apple/Apps/MrReview/Tools/MacUpdates', exception: true)
system('python3', '-I', '-m', 'unittest', 'discover', '-s', 'Apple/Apps/MrReview/Tools/ServerApp/Tests', exception: true)
system('ruby', 'Apple/Apps/MrReview/Tools/Tests/launch_agent_test.rb', exception: true)
system('ruby', 'Apple/Apps/MrReview/Tools/Tests/command_test.rb', exception: true)
