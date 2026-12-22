# frozen_string_literal: true

require "json"
require "minitest"

class ToolTestResults < Minitest::AbstractReporter
  def initialize(expected)
    super()
    @remaining = expected.dup
    @pending_groups = expected.values.map { |item| item[:group] }.uniq
  end

  def record(result)
    id = "#{result.class_name}##{result.name}"
    source = @remaining.delete(id) or raise "Unexpected or repeated Ruby test: #{id}"
    @pending_groups.delete(source[:group]) unless result.skipped?
  end

  def report
    raise "Missing Ruby tests: #{@remaining.keys.join(', ')}" unless @remaining.empty?
    raise "All Ruby tests skipped in #{@pending_groups.join(', ')}" unless @pending_groups.empty?
  end
end

if $PROGRAM_NAME == __FILE__
  require "minitest/autorun"
  # Newer Minitest versions consult the seed before autorun initializes it.
  Minitest.seed = 0 if Minitest.respond_to?(:seed=)
  action = ARGV.shift
  files = JSON.parse(ARGV.shift)
  expected = {}
  files.each do |path, group|
    file = File.expand_path(path)
    require file
    # A later file can reopen a test class and overwrite a method. Capture
    # identities as each file loads so that a duplicate cannot hide a case.
    before = expected.size
    Minitest::Runnable.runnables.each do |klass|
      klass.runnable_methods.sort.each do |method|
        next unless klass.instance_method(method).source_location.first == file

        id = "#{klass.name}##{method}"
        raise "Duplicate Ruby test: #{id}" if expected.key?(id)

        expected[id] = { id: id, file: path, group: group, language: "ruby" }
      end
    end
    raise "No tests loaded from #{path}" if expected.size == before
  end

  if action == "list"
    expected.values.each { |row| puts JSON.generate(row) }
    $stdout.flush
    # The files register Minitest's autorun hook. Inventory must not run them.
    exit! 0
  end

  Minitest.extensions << "tool_tests"
  Minitest.define_singleton_method(:plugin_tool_tests_init) do |_options|
    Minitest.reporter << ToolTestResults.new(expected)
  end
end
