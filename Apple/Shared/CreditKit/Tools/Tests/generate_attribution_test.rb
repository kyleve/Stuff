# frozen_string_literal: true

require "minitest/autorun"
require_relative "../generate-attribution"

class GenerateAttributionTest < Minitest::Test
  FIXTURE = "Apple/Shared/CreditKit/Tools/Tests/Fixtures/MacroPackage.swift"

  def test_binary_bundle_credits_only_declared_pins_and_rejects_an_unknown_identity
    source = {
      "type" => "shippedBinaryPackages",
      "resolved" => "Apple/Shared/CreditKit/Tools/Tests/Fixtures/BinaryPins.json",
      "identities" => ["updates"],
    }
    generate = SOURCE_TYPES.fetch(source["type"]).fetch(:generate)
    entries = generate.call(source)
    assert_equal ["Updates"], entries.map { |entry| entry.fetch("name") }
    assert_equal "library", entries.first.fetch("kind")
    assert_equal "1.2.3", entries.first.fetch("version")
    assert_equal "abcdef", entries.first.fetch("ref")

    source["identities"] << "missing"
    _, error = capture_io { assert_raises(SystemExit) { generate.call(source) } }
    assert_includes error, "missing linked but unresolved"
  end

  # The shipping target links a macro that needs a host-only syntax package.
  def test_macro_packages_are_linked_but_not_shipped
    targets = package_targets(FIXTURE)
    linked = targets.values.flat_map { |target| target["packages"] }.uniq
    shipped = shipped_package_identities(targets, ["Shipping"])

    assert_equal %w[fake-runtime fake-syntax], linked
    assert_equal ["fake-runtime"], shipped
    assert_equal "macro", targets.fetch("FixtureMacro").fetch("kind")
  end
end
