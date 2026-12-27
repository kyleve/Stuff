# frozen_string_literal: true

require "json"
require "minitest"

class FastlaneTestResults < Minitest::AbstractReporter
  def initialize(expected)
    super()
    @remaining = expected.dup
    @pending_files = expected.values.uniq
  end

  def record(result)
    id = "#{result.class_name}##{result.name}"
    source = @remaining.delete(id) or raise "Unexpected or repeated Ruby test: #{id}"
    @pending_files.delete(source) unless result.skipped?
  end

  def report
    raise "Missing Ruby tests: #{@remaining.keys.join(', ')}" unless @remaining.empty?
    raise "All Ruby tests skipped in #{@pending_files.join(', ')}" unless @pending_files.empty?
  end
end

if $PROGRAM_NAME == __FILE__
  require "minitest/autorun"
  # Newer Minitest versions consult the seed before autorun initializes it.
  Minitest.seed = 0 if Minitest.respond_to?(:seed=)
  action = ARGV.shift
  files = ARGV.shift(ARGV.length)
  expected = {}
  files.each do |path|
    file = File.expand_path(path)
    begin
      require file
    rescue SystemExit => e
      # Exiting here bypasses the results reporter, even for later suites.
      raise "#{path} exited while loading (status #{e.status})"
    end
    # A later file can reopen a test class and overwrite a method. Capture
    # identities as each file loads so that a duplicate cannot hide a case.
    before = expected.size
    Minitest::Runnable.runnables.each do |klass|
      klass.runnable_methods.sort.each do |method|
        next unless klass.instance_method(method).source_location.first == file

        id = "#{klass.name}##{method}"
        raise "Duplicate Ruby test: #{id}" if expected.key?(id)

        expected[id] = path
      end
    end
    raise "No tests loaded from #{path}" if expected.size == before
  end

  if action == "list"
    expected.each do |id, path|
      puts JSON.generate(id: id, file: path, group: path, language: "ruby")
    end
    $stdout.flush
    # The files register Minitest's autorun hook. Inventory must not run them.
    exit! 0
  end

  Minitest.extensions << "fastlane_tests"
  Minitest.define_singleton_method(:plugin_fastlane_tests_init) do |_options|
    Minitest.reporter << FastlaneTestResults.new(expected)
  end
end
