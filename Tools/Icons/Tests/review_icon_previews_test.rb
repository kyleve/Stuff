# frozen_string_literal: true

require "json"
require "open3"
require "fileutils"
require "minitest/autorun"
require "tmpdir"
require_relative "../review_icon_previews"

class ReviewIconPreviewsTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir
    @output = File.join(@root, "Apple/Apps/MrReview/MrReviewUI/Sources/IconPreviews")
    FileUtils.mkdir_p(@output)
    File.write(File.join(@output, "Old.png"), "old")
    FileUtils.mkdir_p(File.join(@root, "Apps"))
    @project = File.join(@root, "Apps/Project.swift")
    File.write(@project, <<~PROJECT)
      .target(
          name: "MrReview",
          "ASSETCATALOG_COMPILER_APPICON_NAME": "Primary",
          "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES": "Beta Alpha",
      )
    PROJECT
    %w[Alpha Beta Primary].each do |name|
      source = File.join(@root, "Apple/Apps/MrReview/App/Resources/#{name}.icon")
      FileUtils.mkdir_p(source)
      File.write(File.join(source, "icon.json"), "{}")
    end
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_command_validates_and_publishes_only_the_requested_catalog
    root = Repository.root(__FILE__)
    FileUtils.mkdir_p([File.join(@root, ".git"), File.join(@root, "Tools/Icons")])
    %w[icons Tools/Icons/review_icon_previews.rb Tools/file_transaction.rb Tools/repository.rb].each do |file|
      FileUtils.cp(File.join(root, file), File.join(@root, file))
    end
    compiler = File.join(@root, "Applications/Icon Composer.app/Contents/Executables/ictool")
    FileUtils.mkdir_p(File.dirname(compiler))
    File.write(compiler, <<~'SH')
      #!/bin/sh
      test "$2" = --export-image && test "$3" = --output-file || exit 3
      printf '%s' "$8" > "$4"
    SH
    runner = File.join(@root, "mise")
    File.write(runner, "#!/bin/sh\nshift 2\nexec \"$@\"\n")
    File.chmod(0o755, runner, compiler)
    env = { "DEVELOPER_DIR" => File.join(@root, "Developer"), "PATH" => "#{@root}:#{ENV.fetch('PATH')}" }
    command = [env, File.join(@root, "icons"), "--mr-review", "--refresh-previews"]
    assert Open3.capture3(*command, "--dry-run").last.success?
    refute Open3.capture3(*command, "--list").last.success?
    refute Open3.capture3(*command[0...-1], "--list", "--refresh-previews").last.success?
    assert_equal ["Old.png"], Dir.children(@output)
    assert Open3.capture3(*command).last.success?
    assert_equal "Dark", File.read(File.join(@output, "Primary-Dark.png"))
    refute File.exist?(File.join(@root, "Apple/Apps/Where"))
  end

  def test_stages_both_appearances_in_the_order_the_app_registers
    render = ->(source, mode, path) { File.write(path, "#{File.basename(source)} #{mode}") }
    tool = ReviewIconPreviews.new(root: @root, renderer: render)
    assert_equal %w[Primary Beta Alpha], tool.refresh(dry_run: true)
    assert_equal ["Old.png"], Dir.children(@output)
    tool.refresh(dry_run: false)
    data = JSON.parse(File.read(File.join(@output, "AppIcons.json")))
    assert_equal %w[primary beta alpha], data.fetch("icons").map { |icon| icon.fetch("id") }
    refute File.exist?(File.join(@output, "Old.png"))
    data.fetch("icons").each do |icon|
      name = icon.fetch("assetName")
      assert_equal "#{name}.icon Default", File.read(File.join(@output, "#{name}.png"))
      assert_equal "#{name}.icon Dark", File.read(File.join(@output, "#{name}-Dark.png"))
    end
  end

  def test_failed_export_leaves_the_whole_previous_catalog_in_place
    render = lambda do |_source, mode, path|
      File.write(path, "render") unless mode == "Dark"
    end
    tool = ReviewIconPreviews.new(root: @root, renderer: render)
    assert_raises(RuntimeError) { tool.refresh(dry_run: false) }
    assert_equal ["Old.png"], Dir.children(@output)
  end

  def test_refuses_ambiguous_ids_before_starting_icon_composer
    File.write(@project, File.read(@project).sub("Beta Alpha", "Beta primary"))
    tool = ReviewIconPreviews.new(root: @root, renderer: ->(*) { flunk })
    assert_raises(ArgumentError) { tool.refresh(dry_run: false) }
  end
end
