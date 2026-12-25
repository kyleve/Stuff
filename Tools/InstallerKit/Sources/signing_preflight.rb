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

  def self.check(controller, source)
    require File.join(controller, 'Tools/InstallerKit/signing_workflow')
    apps = JSON.parse(File.read(File.join(controller, '.github/installer-apps.json')))
    descriptors = JSON.parse(File.read(InstallerSigning::Workflow::DESCRIPTORS))

    apps.each do |app|
      app_id = app.fetch('id')
      directory = app['sourceDirectory']
      # CI also probes the deployed signing workflow. Its old registration
      # would skip the moved reader and miss invalid build settings.
      directory = 'Apple/Apps/MrReview/App' if app_id == 'mrreview' && directory == 'MrReview'
      next unless source_available?(source, directory)

      workflow = InstallerSigning::Workflow.new(nil, app: app_id, source: source)
      descriptor = descriptors.fetch(app_id)
      expected = descriptor.fetch('targets').map { |target| target.fetch('name') }.sort

      # Use the controller's real Xcode query, including controllers that
      # already shipped without a public preflight entry point.
      entries = workflow.send(:build_settings)
      actual = entries.map { |entry| entry.fetch('target') }.sort
      raise ArgumentError, "#{app_id}: expected targets #{expected}, found #{actual}" unless actual == expected

      identifiers = entries.map do |entry|
        target = entry.fetch('target')
        settings = entry.fetch('buildSettings')
        descriptor.fetch('required_settings').each do |key, value|
          raise ArgumentError, "#{app_id}/#{target}: unexpected #{key}" unless settings[key] == value
        end
        identifier = settings.fetch('PRODUCT_BUNDLE_IDENTIFIER')
        unless identifier.is_a?(String) && /\A[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+\z/.match?(identifier)
          raise ArgumentError, "#{app_id}/#{target}: expected an explicit bundle identifier"
        end
        identifier
      end
      raise ArgumentError, "#{app_id}: targets must have distinct bundle identifiers" unless identifiers.uniq == identifiers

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
    InstallerSigningPreflight.check(*ARGV.map { |path| File.realpath(path) })
  rescue ArgumentError, KeyError, SystemCallError, JSON::ParserError => e
    abort "error: #{e.message}"
  end
end
