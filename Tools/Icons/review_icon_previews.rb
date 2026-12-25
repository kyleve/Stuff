# frozen_string_literal: true

require "json"
require "tmpdir"
require_relative "../file_transaction"
require_relative "../repository"

# Unlike Where's PNG catalog, Mr Review uses layered Icon Composer documents.
# Xcode compiles them into app icons that SwiftUI cannot load by asset name.
class ReviewIconPreviews
  def initialize(root:, renderer:)
    @root = root
    @renderer = renderer
  end

  def refresh(dry_run:)
    names = icon_names
    parent = File.join(@root, "Apple/Apps/MrReview/MrReviewUI/Sources")
    Dir.mktmpdir("review-icons", parent) do |work|
      stage = File.join(work, "IconPreviews")
      Dir.mkdir(stage)
      icons = names.map do |name|
        input = File.join(@root, "Apple/Apps/MrReview/App/Resources", "#{name}.icon")
        raise ArgumentError, "Missing Icon Composer artwork for #{name}" unless File.file?(File.join(input, "icon.json"))

        { "Default" => "#{name}.png", "Dark" => "#{name}-Dark.png" }.each do |appearance, file|
          path = File.join(stage, file)
          @renderer.call(input, appearance, path)
          raise "Could not export #{file}" unless File.size?(path)
        end
        { id: name.downcase, displayName: name, assetName: name, previewImageName: name }
      end
      File.write(File.join(stage, "AppIcons.json"), JSON.pretty_generate(icons: icons) + "\n")
      unless dry_run
        transaction = FileTransaction.new
        transaction.replace(target: File.join(parent, "IconPreviews"), staged: stage)
        transaction.commit
      end
    end
    names
  end

  private

  # The first entry restores the primary icon through UIKit's nil name.
  def icon_names
    project = File.read(File.join(@root, "Apps/Project.swift"))
    target = project.partition('name: "MrReview",').last.partition(".target(\n").first
    primary = target[/"ASSETCATALOG_COMPILER_APPICON_NAME": "([^"]+)"/, 1]
    alternates = target[/"ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES": "([^"]+)"/, 1]
    names = [primary, *alternates.to_s.split]
    unless alternates && names.all? { |name| /\A[A-Za-z][A-Za-z0-9]*\z/.match?(name) } &&
           names.map(&:downcase).uniq.length == names.length
      raise ArgumentError, "Check MrReview primary and alternate icon names in Apps/Project.swift"
    end

    names
  end
end

if $PROGRAM_NAME == __FILE__
  developer = ENV.fetch("DEVELOPER_DIR") { IO.popen(%w[xcode-select -p], &:read).strip }
  compiler = File.expand_path("../Applications/Icon Composer.app/Contents/Executables/ictool", developer)
  abort "Select an Xcode with Icon Composer to render Mr Review previews." unless File.executable?(compiler)
  render = lambda do |input, appearance, output|
    system(compiler, input, "--export-image", "--output-file", output, "--platform", "iOS",
           "--rendition", appearance, "--width", "512", "--height", "512", "--scale", "1", exception: true)
  end
  command = ReviewIconPreviews.new(root: Repository.root(__FILE__), renderer: render)
  dry_run = ENV.fetch("DRY_RUN") == "true"
  puts "#{dry_run ? 'Validated' : 'Rendered'} Mr Review previews for #{command.refresh(dry_run: dry_run).join(', ')}."
end
