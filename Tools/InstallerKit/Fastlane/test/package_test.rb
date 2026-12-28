# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'tmpdir'

class SigningPackageTest < Minitest::Test
  # Bundler path dependencies can load files missing from the packaged gem.
  def test_only_the_unpacked_library_supplies_the_public_operations
    Dir.mktmpdir('unpacked signing ') do |dir|
      gem = File.join(dir, 'stuff_signing.gem')
      ruby = RbConfig.ruby
      build, status = Open3.capture2e(ruby, '-S', 'gem', 'build', 'stuff_signing.gemspec',
                                      '--output', gem, chdir: File.expand_path('..', __dir__))
      assert status.success?, build
      unpack, status = Open3.capture2e(ruby, '-S', 'gem', 'unpack', gem, chdir: dir)
      assert status.success?, unpack

      lib = File.realpath(File.join(dir, 'stuff_signing/lib'))
      script = <<~'RUBY'
        require 'stuff_signing'
        methods = StuffSigning.public_instance_methods(false)
        abort "Unexpected API: #{methods}" unless methods.sort == %i[archive refresh register_device]
        methods.each do |name|
          file, = StuffSigning.instance_method(name).source_location
          abort "Loaded #{file}" unless File.realpath(file).start_with?(ARGV.fetch(0) + '/')
        end
      RUBY
      output, status = Open3.capture2e(ruby, '--disable-gems', '-I', lib, '-e', script, lib,
                                       chdir: dir, unsetenv_others: true)
      assert status.success?, output
    end
  end
end
