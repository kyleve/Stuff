# frozen_string_literal: true

Dir.chdir(File.expand_path('../..', __dir__))
system('swift', 'test', '--package-path', 'MrReview/API', exception: true)
system('swift', 'test', '--package-path', 'MrReview/Portable', '--disable-automatic-resolution', exception: true)
