# frozen_string_literal: true

require "tmpdir"
require_relative "../../Tools/file_transaction"

port = ARGV.fetch(0) { abort "Pass the local North Gower prototype port." }
resources = File.expand_path("../../Apple/Apps/NorthGower/Resources", __dir__)

# The catalog indexes slices of four other files. Finish every download and
# texture copy before replacing any part of a working scene.
Dir.mktmpdir(".north-gower-", File.dirname(resources)) do |stage|
  system("node", File.join(__dir__, "export-apple.mjs"), port, stage, exception: true)
  transaction = FileTransaction.new
  Dir.each_child(stage) do |name|
    staged = File.join(stage, name)
    target = File.join(resources, name)
    next if File.file?(target) && FileUtils.compare_file(staged, target)

    transaction.replace(target: target, staged: staged)
  end
  transaction.commit
end
