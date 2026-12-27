# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require_relative '../ruby_imports'

class RubyImportsTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir('ruby imports ü')
    git('init', '-q')
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_guarded_cycle_reports_actual_callers
    write('entry.rb', "# start\nrequire_relative 'first.rb'\n")
    write('first.rb', "def reload\n  ::Kernel.require_relative 'last'\nend\n")
    write('last.rb', "Kernel.require_relative 'entry' if ENV['REFRESH']\n")
    git('add', 'first.rb', 'last.rb')

    message = failure
    assert_includes message, "entry.rb:2 -> first.rb"
    assert_includes message, "first.rb:2 -> last.rb"
    assert_includes message, "last.rb:1 -> entry.rb"
  end

  def test_new_shebang_command_imports_the_library_beside_it
    write('tool', "#!/usr/bin/env ruby\nrequire_relative 'tool'\n")
    assert_includes failure, 'tool:2: unresolved'
    write('tool.rb', '')
    assert_equal({ 'tool.rb' => 2 }, RubyImports.check(@root).fetch('tool'))
  end

  def test_ignores_non_imports_and_never_runs_the_source
    write('Fastfile', <<~'RUBY')
      raise "do not run"
      require_relative 'helper'
      # require_relative 'absent'
      message = "require_relative 'unknown'"
      Other::Kernel.require_relative path
      receiver.require_relative 'not a load'
    RUBY
    write('helper.rb', '')
    write('empty', '')
    assert_equal({ 'helper.rb' => 2 }, RubyImports.check(@root).fetch('Fastfile'))
  end

  def test_rejects_self_imports_and_unresolvable_or_computed_paths
    write('self.rb', "self.require_relative 'self'")
    assert_includes failure, 'self.rb:1 -> self.rb'
    write('self.rb', '')
    write('tool.gemspec', "require_relative 'Self.rb'")
    assert_includes failure, 'tool.gemspec:1: unresolved'
    write('tool.gemspec', "require_relative '../missing'")
    assert_includes failure, 'tool.gemspec:1: unresolved'
    write('tool.gemspec', 'require_relative "./#{name}"')
    assert_includes failure, 'tool.gemspec:1: require_relative needs a literal path'
  end

  LIB = 'Tools/InstallerKit/Fastlane/lib'
  ENTRY = "#{LIB}/stuff_signing.rb"
  HELPER = "#{LIB}/stuff_signing/options.rb"
  FASTFILE = 'fastlane/Fastfile'

  def test_gem_name_and_relative_imports_share_the_same_cycle_check
    write('Tools/InstallerKit/Fastlane/stuff_signing.gemspec', 'abort "must not evaluate the gemspec"')
    write(FASTFILE, "require 'stuff_signing'")
    write(ENTRY, "require_relative 'stuff_signing/options'")
    write(HELPER, "require 'json'\nMarshal.load(data)")
    edges = RubyImports.check(@root)
    assert_equal({ ENTRY => 1 }, edges.fetch(FASTFILE))
    assert_equal({ HELPER => 1 }, edges.fetch(ENTRY))

    write(HELPER, "def debug\n  ::Kernel.require 'stuff_signing' if enabled?\nend")
    message = failure
    assert_includes message, "#{ENTRY}:1 -> #{HELPER}"
    assert_includes message, "#{HELPER}:2 -> #{ENTRY}"
  end

  def test_only_the_gem_can_import_private_helpers
    write(ENTRY, "require 'stuff_signing/options'")
    write(HELPER, '')
    write("#{LIB}/new_helper.rb", '')
    write('tool.rb', "require 'stuff_signing'")
    assert_equal({ HELPER => 1 }, RubyImports.check(@root).fetch(ENTRY))
    ["require 'stuff_signing/options'", "require_relative '#{HELPER}'", "require './#{HELPER}'",
     "require_relative '#{ENTRY}'", "require 'new_helper'", "require 'Stuff_Signing/options'",
     "require './#{HELPER.downcase}'"].each do |call|
      write('tool.rb', call)
      assert_includes failure, "tool.rb:1: use require 'stuff_signing'"
    end
    write('tool.rb', "require 'stuff_signing/absent'")
    assert_includes failure, 'unresolved require'
  end

  def test_library_cannot_reach_checkout_code_or_its_own_tests
    write('Tools/repository.rb', '')
    write('Tools/InstallerKit/Fastlane/test/fixture.rb', '')
    %w[../../../repository ../test/fixture].each do |path|
      write(ENTRY, "require_relative '#{path}'")
      assert_includes failure, "#{ENTRY}:1: stuff_signing cannot load checkout file"
    end
    %w[Tools/repository nested/../../../../repository nested/../../test/fixture].each do |path|
      write(ENTRY, "require '#{path}'")
      assert_includes failure, "#{ENTRY}:1: stuff_signing cannot load checkout file"
    end
  end

  def test_dynamic_loads_are_restricted_only_in_the_library_and_fastfile
    write('unrelated.rb', "require feature\nload path")
    [ENTRY, FASTFILE].each do |file|
      write(file, "require 'json'")
      RubyImports.check(@root)
      ['require feature', 'Kernel.require "stuff_signing/#{part}"',
       'load path', 'Object.autoload :Options, "options"', "import '../Fastfile'"].each do |call|
        write(file, call)
        assert_includes failure, "#{file}:1:"
      end
      write(file, '')
    end
  end

  def test_invalid_unavailable_and_linked_sources_fail_closed
    write('Rakefile', 'def broken(')
    assert_includes failure, 'Rakefile:1:'
    write('Rakefile', '')
    write('command', "#!/usr/bin/env -S ruby -w\n")
    git('add', 'command')
    File.unlink(File.join(@root, 'command'))
    assert_includes failure, 'command: missing'
    File.symlink('Rakefile', File.join(@root, 'linked.rb'))
    git('rm', '-q', '--cached', 'command')
    assert_includes failure, 'linked.rb: linked'
  end

  private

  def failure
    assert_raises(RubyImports::Error) { RubyImports.check(@root) }.message
  end

  def write(file, contents)
    FileUtils.mkdir_p(File.dirname(File.join(@root, file)))
    File.write(File.join(@root, file), contents)
  end

  def git(*args)
    system('git', *args, chdir: @root, exception: true)
  end
end
