# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = 'stuff_signing'
  spec.version = '0.1.0'
  spec.authors = ['Stuff contributors']
  spec.summary = 'Private Fastlane integration for InstallerKit'
  spec.license = 'Apache-2.0'
  spec.homepage = 'https://github.com/kyleve/Stuff'
  spec.metadata = { 'allowed_push_host' => 'https://example.invalid' }
  spec.files = Dir.glob('lib/**/*.rb', base: __dir__)
  spec.add_dependency 'fastlane', '= 2.241.1'
end
