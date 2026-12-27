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
    write('tool.gemspec', "require_relative '../missing'")
    assert_includes failure, 'tool.gemspec:1: unresolved'
    write('tool.gemspec', 'require_relative "./#{name}"')
    assert_includes failure, 'tool.gemspec:1: require_relative needs a literal path'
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
    File.write(File.join(@root, file), contents)
  end

  def git(*args)
    system('git', *args, chdir: @root, exception: true)
  end
end
