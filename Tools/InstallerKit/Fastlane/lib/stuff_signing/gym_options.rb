# frozen_string_literal: true

require 'shellwords'

class StuffSigning
  module GymOptions
    def self.for_archive(app:, output:, plan:)
      arguments = ['SWIFT_OPTIMIZATION_LEVEL=-O', 'GCC_OPTIMIZATION_LEVEL=s', "INSTALLER_APP_ID=#{app}"]
      %w[INSTALLER_REPOSITORY_URL INSTALLER_CHANNEL INSTALLER_RUN INSTALLER_ATTEMPT INSTALLER_FEED_URL].each do |key|
        arguments << "#{key}=#{ENV.fetch(key)}" if ENV[key] && !ENV[key].empty?
      end
      {
        workspace: plan.fetch('workspace'), scheme: plan.fetch('scheme'),
        configuration: plan.fetch('configuration'), destination: 'generic/platform=iOS',
        archive_path: File.join(output, "#{plan.fetch('product')}.xcarchive"),
        derived_data_path: File.join(output, 'DerivedData'), output_directory: File.join(output, 'export'),
        output_name: "#{plan.fetch('product')}.ipa", buildlog_path: File.join(output, 'logs'),
        # Gym 2.241.1 rejects release-testing. Xcode still accepts this alias.
        export_method: 'ad-hoc', skip_profile_detection: true, xcodebuild_formatter: '',
        xcargs: arguments.shelljoin,
        # A plist path prevents build_app from replacing validated UUIDs with Match names.
        export_options: plan.fetch('export_options')
      }
    end
  end
  private_constant :GymOptions
end
