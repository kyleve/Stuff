# frozen_string_literal: true

require_relative '../../../../Tools/repository'

Dir.chdir(Repository.root(__FILE__))
system('swift', 'test', '--package-path', 'Apple/Apps/MrReview/API', exception: true)
system('swift', 'test', '--package-path', 'Apple/Apps/MrReview/Portable', '--disable-automatic-resolution', exception: true)
