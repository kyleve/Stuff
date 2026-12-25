#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "Release/Sources/region_release"

if __FILE__ == $PROGRAM_NAME
  begin
    RegionRelease.new.run(ARGV)
  rescue StandardError => error
    warn error.message
    exit 1
  end
end
