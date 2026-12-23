# frozen_string_literal: true

module InstallerSigning
  # The unsigned probe and Match must agree on which generated products the
  # trusted host and extensions authorize, regardless of Xcode's output order.
  module Targets
    def self.identifiers(app, descriptor, entries, team: nil)
      names = descriptor.fetch('targets').map { |target| target.fetch('name') }
      actual = entries.map { |entry| entry.fetch('target') }
      unless actual.sort == names.sort
        raise ArgumentError, "#{app}: expected targets #{names}, found #{actual}"
      end

      settings = entries.to_h { |entry| [entry.fetch('target'), entry.fetch('buildSettings')] }
      identifiers = names.map do |name|
        values = settings.fetch(name)
        suffix = name == names.first ? 'app' : 'appex'
        expected = descriptor.fetch('required_settings').merge('FULL_PRODUCT_NAME' => "#{name}.#{suffix}")
        expected['DEVELOPMENT_TEAM'] = team if team
        expected.each do |key, value|
          raise ArgumentError, "#{app}/#{name}: unexpected #{key}" unless values[key] == value
        end
        identifier = values.fetch('PRODUCT_BUNDLE_IDENTIFIER')
        unless identifier.is_a?(String) && /\A[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+\z/.match?(identifier)
          raise ArgumentError, "#{app}/#{name}: expected an explicit bundle identifier"
        end
        identifier
      end
      raise ArgumentError, "#{app}: targets must have distinct bundle identifiers" unless identifiers.uniq == identifiers
      raise ArgumentError, "#{app}: unexpected host bundle identifier" unless identifiers.first == descriptor.fetch('bundleIdentifier')

      identifiers
    end
  end
end
