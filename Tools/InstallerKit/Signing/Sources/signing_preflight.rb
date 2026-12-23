# frozen_string_literal: true

require 'json'
require 'open3'

module InstallerSigningPreflight
  def self.source_available?(source, directory)
    return true if directory.nil?

    unless directory.is_a?(String) && %r{\A[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*\z}.match?(directory)
      raise ArgumentError, 'Invalid registered source directory'
    end

    directory.split('/').each do |part|
      source = File.join(source, part)
      raise ArgumentError, 'Linked app source directory' if File.symlink?(source)
      return false unless File.exist?(source)
      raise ArgumentError, 'Expected an app source directory' unless File.directory?(source)
    end
    true
  end

  # During rollout the trusted main checkout can still use two files. Read
  # both from that controller, never from the workspace under examination.
  def self.descriptors(controller)
    return InstallerSigning::Workflow.descriptors if InstallerSigning::Workflow.respond_to?(:descriptors)

    apps = JSON.parse(File.read(File.join(controller, '.github/installer-apps.json')))
    signing = JSON.parse(File.read(InstallerSigning::Workflow::DESCRIPTORS))
    apps.to_h do |app|
      id = app.fetch('id')
      directory = app['sourceDirectory']
      # A server-only checkout has the old family directory but no reader.
      directory = 'Apple/Apps/MrReview/App' if id == 'mrreview' && directory == 'MrReview'
      [id, signing.fetch(id).merge('bundleIdentifier' => app.fetch('bundleIdentifier'),
                                   'sourceDirectory' => directory, 'optionalSource' => !directory.nil?)]
    end
  end

  def self.check(controller, source)
    descriptors(controller).each do |app_id, descriptor|
      directory = descriptor.fetch('sourceDirectory')
      unless source_available?(source, directory)
        next if descriptor.fetch('optionalSource')

        raise ArgumentError, "#{app_id}: missing required app source directory #{directory}"
      end
      workflow = InstallerSigning::Workflow.new(nil, app: app_id, source: source)
      expected = descriptor.fetch('targets').map { |target| target.fetch('name') }.sort

      # Use the controller's real Xcode query, including controllers that
      # already shipped without a public preflight entry point.
      InstallerSigning::Targets.identifiers(app_id, descriptor, workflow.send(:build_settings))

      build = workflow.build_options(source, nil)
      workspace = build.fetch(:workspace)
      raise ArgumentError, "#{app_id}: workspace is missing at #{workspace}" unless File.directory?(workspace)

      listing, status = Open3.capture2('mise', 'exec', '--', 'xcodebuild', '-list', '-json', '-workspace',
                                       workspace, chdir: source)
      raise ArgumentError, "#{app_id}: could not list schemes in #{workspace}" unless status.success?

      scheme = build.fetch(:scheme)
      unless JSON.parse(listing).fetch('workspace').fetch('schemes').include?(scheme)
        raise ArgumentError, "#{app_id}: scheme #{scheme} is missing from #{workspace}"
      end

      puts "#{app_id}: #{expected.join(', ')} in #{File.basename(workspace)} (#{scheme})"
    end
  end
end

if $PROGRAM_NAME == __FILE__
  abort "Usage: #{File.basename(__FILE__)} CONTROLLER_CHECKOUT GENERATED_SOURCE_CHECKOUT" unless ARGV.length == 2

  begin
    controller, source = ARGV.map { |path| File.realpath(path) }
    # CI starts one unsigned process per pinned controller. Even old controllers
    # expose this entry point. Load the current validator last so older target
    # checks cannot replace it. The selected source supplies only Xcode inputs.
    Dir.chdir(controller) do
      require './Tools/InstallerKit/signing_workflow'
    end
    require_relative 'signing_targets'
    InstallerSigningPreflight.check(controller, source)
  rescue ArgumentError, KeyError, SystemCallError, JSON::ParserError => e
    abort "error: #{e.message}"
  end
end
