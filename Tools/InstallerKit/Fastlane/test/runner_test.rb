# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'tmpdir'

class FastlaneRunnerTest < Minitest::Test
  RUNNER = File.expand_path('../run_tests.rb', __dir__)
  LANE = <<~RUBY
    class LaneTest < Minitest::Test
      def test_archive
        assert true
      end
    end
  RUBY

  def test_one_file_cannot_replace_another_files_case
    assert_rejected(LANE, 'Duplicate Ruby test: LaneTest#test_archive')
  end

  def test_passing_lane_cannot_hide_a_skipped_package
    assert_rejected(<<~RUBY, 'All Ruby tests skipped in package_test.rb')
      class PackageTest < Minitest::Test
        def test_package
          skip 'unavailable'
        end
      end
    RUBY
  end

  def test_early_exit_cannot_report_a_partial_inventory
    assert_rejected('exit 0', 'package_test.rb exited while loading', action: 'list')
  end

  private

  def assert_rejected(package, message, action: 'run')
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, 'lane_test.rb'), LANE)
      File.write(File.join(dir, 'package_test.rb'), package)
      output, status = Open3.capture2e(
        RbConfig.ruby, RUNNER, action, 'lane_test.rb', 'package_test.rb', chdir: dir
      )
      refute status.success?, output
      assert_includes output, message
    end
  end
end
