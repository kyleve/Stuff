# frozen_string_literal: true

# The service exercises the real Apple transport against a disposable checkout.
# Keep local affected runs and the required Mac job on the same package pins.
Dir.chdir(File.expand_path('../..', __dir__))
system('npx', '--no-install', 'playwright', 'install', '--only-shell', 'chromium', exception: true)
system('node', '--test', 'MrReview/Tools/Render/render.test.mjs', exception: true)
system('swift', 'test', '--package-path', 'MrReview/API', exception: true)
%w[Portable Tools].each do |package|
  system('swift', 'test', '--package-path', "MrReview/#{package}", '--disable-automatic-resolution', exception: true)
end
system('python3', '-I', 'MrReview/Tools/ACP/test.py', exception: true)
system('python3', '-I', '-m', 'unittest', 'discover', '-s', 'MrReview/Tools/MacUpdates', exception: true)
system('ruby', 'MrReview/Tools/Tests/launch_agent_test.rb', exception: true)
system('ruby', 'MrReview/Tools/Tests/command_test.rb', exception: true)
