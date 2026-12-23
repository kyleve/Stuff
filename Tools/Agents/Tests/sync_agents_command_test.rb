# frozen_string_literal: true

require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"
require_relative "../../repository"

class SyncAgentsCommandTest < Minitest::Test
  REPOSITORY = Repository.root(__FILE__)

  def setup
    @root = Dir.mktmpdir("sync agents ü ")
    FileUtils.mkdir_p([File.join(@root, ".git"), File.join(@root, "Tools"), File.join(@root, ".agents", "skills", "example")])
    _, error, status = Open3.capture3("git", "init", "-q", @root)
    raise error unless status.success?
    File.write(File.join(@root, "AGENTS.md"), "# Root\n")
    %w[sync-agents check-agents].each { |name| FileUtils.cp(File.join(REPOSITORY, name), @root) }
    %w[repository file_transaction agent_skill agent_skill_installer agent_files agent_markdown agent_guidance agent_compatibility].each do |name|
      directory = case name
      when "repository" then "Tools"
      when "file_transaction" then "Tools/Shared/FileTransaction/Sources"
      else "Tools/Agents/Sources"
      end
      FileUtils.mkdir_p(File.join(@root, directory))
      FileUtils.cp(File.join(REPOSITORY, directory, "#{name}.rb"), File.join(@root, directory))
    end
    @manifest = File.join(@root, ".agents", "external-skills.json")
    File.write(@manifest, JSON.generate("example" => { "repo" => "owner/repo", "path" => "example", "ref" => "123" }))
    @skill = File.join(@root, ".agents", "skills", "example", "SKILL.md")
    File.write(@skill, "old invalid skill")
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_fetch_failure_reports_status_and_retains_existing_files
    bin = File.join(@root, "bin")
    FileUtils.mkdir_p(bin)
    git = File.join(bin, "git")
    File.write(git, "#!/bin/sh\ncase \"$*\" in *fetch*) echo 'fixture fetch failure' >&2; exit 7;; esac\n")
    File.chmod(0o755, git)
    before = File.binread(@manifest)
    stdout, stderr, status = Open3.capture3({ "PATH" => "#{bin}:/usr/bin:/bin" }, RbConfig.ruby,
      File.join(@root, "sync-agents"), "--install", chdir: Dir.tmpdir)
    assert_equal 1, status.exitstatus
    assert_empty stdout
    assert_includes stderr, "Failed to fetch owner/repo@123"
    assert_includes stderr, "fixture fetch failure"
    assert_equal before, File.binread(@manifest)
    assert_equal "old invalid skill", File.read(@skill)
    refute_path_exists File.join(@root, ".claude")
  end

  def test_check_is_read_only_and_reports_optional_absent_installations
    FileUtils.rm_r(File.dirname(@skill))
    FileUtils.mkdir_p(File.join(@root, ".agents/skills/local"))
    File.write(File.join(@root, ".agents/skills/local/SKILL.md"), "---\nname: local\ndescription: Test\n---\n")
    before = snapshot
    stdout, stderr, status = check_guidance
    assert_predicate status, :success?, stderr
    assert_empty stderr
    assert_includes stdout, "checks passed"
    assert_includes stdout, "External skills absent (layout checks skipped): example"
    assert_includes stdout, "Claude skill links absent (allowed): 1"
    assert_equal before, snapshot
    refute_path_exists File.join(@root, ".claude")
    refute_path_exists File.join(@root, "CLAUDE.md")
  end

  def test_check_rejects_legacy_copies_without_changing_them
    File.write(@skill, "---\nname: example\ndescription: Test\n---\n")
    FileUtils.mkdir_p(File.join(@root, ".claude"))
    FileUtils.cp_r(File.join(@root, ".agents/skills"), File.join(@root, ".claude/skills"))
    File.write(File.join(@root, "CLAUDE.md"), "<!-- Generated from AGENTS.md — do not edit directly -->\n\n# Root\n")
    before = snapshot
    stdout, stderr, status = check_guidance
    assert_equal 1, status.exitstatus
    assert_includes stdout, "checks failed"
    assert_includes stderr, "legacy generated instructions"
    assert_includes stderr, "expected a link to an installed canonical skill"
    assert_equal before, snapshot
  end

  def test_conflict_reports_the_path_before_any_command_mutation
    FileUtils.mkdir_p(File.join(@root, ".claude/skills/example"))
    File.write(File.join(@root, ".claude/skills/example/SKILL.md"), "local edits")
    before = snapshot
    stdout, stderr, status = run_command
    assert_equal 1, status.exitstatus
    assert_empty stdout
    assert_includes stderr, ".claude/skills/example: unrecognized or changed local content; preserved"
    assert_equal before, snapshot
  end

  def test_invalid_action_inputs_do_not_migrate_existing_copies
    FileUtils.mkdir_p(File.join(@root, ".claude"))
    FileUtils.cp_r(File.join(@root, ".agents/skills"), File.join(@root, ".claude/skills"))
    File.write(File.join(@root, "CLAUDE.md"), "<!-- Generated from AGENTS.md — do not edit directly -->\n\n# Root\n")
    valid_manifest = File.read(@manifest)
    cases = [
      [valid_manifest, ["--add", "not-a-github-url"], "Could not parse GitHub repo"],
      [valid_manifest, ["--add", "https://github.com/owner/repo", "../invalid"], "invalid skill name"],
      ["[]", ["--install"], "must contain an object"],
      [JSON.generate("bad/name" => {}), [], "invalid skill name"],
    ]
    cases.each do |manifest, arguments, diagnostic|
      File.write(@manifest, manifest)
      before = snapshot
      stdout, stderr, status = run_command(*arguments)
      assert_equal 1, status.exitstatus
      assert_empty stdout
      assert_includes stderr, diagnostic
      assert_equal before, snapshot
    end
  end

  def test_check_fails_on_invalid_installed_guidance_without_repairing_it
    before = snapshot
    stdout, stderr, status = check_guidance
    assert_equal 1, status.exitstatus
    assert_includes stderr, "missing YAML frontmatter"
    assert_includes stdout, "checks failed"
    assert_equal before, snapshot
  end

  def test_broken_link_fails_the_checker_but_does_not_block_setup
    FileUtils.rm_r(File.dirname(@skill))
    File.write(File.join(@root, "AGENTS.md"), "[Missing](gone.md)\n")
    before = snapshot
    stdout, stderr, status = check_guidance
    assert_equal 1, status.exitstatus
    assert_includes stdout, "checks failed"
    assert_includes stderr, "AGENTS.md:1: missing local link gone.md"
    assert_equal before, snapshot

    FileUtils.rm(File.join(@root, "Tools/Agents/Sources/agent_guidance.rb"))
    File.write(@manifest, "{}")
    _, stderr, status = run_command("--install")
    assert_predicate status, :success?, stderr
  end

  def test_old_check_flag_never_runs_a_sync
    before = snapshot
    [[], ["--install"], ["--update"], ["--add", "https://github.com/owner/repo"], ["--git-add"]].each do |arguments|
      stdout, stderr, status = run_command("--check", *arguments)
      assert_equal 1, status.exitstatus
      assert_empty stdout
      assert_includes stderr, "check-agents"
    end
    assert_equal before, snapshot
  end

  private

  def check_guidance
    Open3.capture3(RbConfig.ruby, File.join(@root, "check-agents"), chdir: Dir.tmpdir)
  end

  def run_command(*arguments)
    Open3.capture3(RbConfig.ruby, File.join(@root, "sync-agents"), *arguments, chdir: Dir.tmpdir)
  end

  def snapshot
    Dir.glob(File.join(@root, "**", "*"), File::FNM_DOTMATCH).reject { |path| File.directory?(path) }.to_h do |path|
      [path, [File.binread(path), File.stat(path).mtime, File.stat(path).mode]]
    end
  end
end
