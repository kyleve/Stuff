#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates RegionKit's subdivision and country boundary files and the `regions.json`
# manifest that `RegionCatalog` loads.
#
# The installed release under Tools/source/release pins the normalized US and
# Canadian inputs. European inputs have a separate public ODbL release.
# See the RegionKit README for refresh, offline replay and adoption commands.

require "digest"
require "json"
require "zlib"
require "fileutils"
require "tmpdir"
require_relative "../../../../../Tools/Shared/Sources/file_transaction"
require_relative "tiny_wkb"
require_relative "region_artwork"

# Source inputs (not bundled) live next to this script; generated output goes
# into the bundled Resources directory.
SOURCE = File.join(__dir__, "source")
RESOURCES = File.expand_path("../Sources/Resources", __dir__)

# Where's existing US tracking choices.
US_TRACKING_CODES = %w[
  AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT
  NE NV NH NJ NM NY NC ND OH OK OR PA PR RI SC SD TN TX UT VT VA WA WV WI WY
].freeze

# The handful of regions that already carry a translated string-catalog entry
# (`Localizable.xcstrings`). Everything else falls back to the manifest `name`
# (state names are proper nouns we ship in English). Keyed by region id.
LOCALIZATION_KEYS = {
  "us-CA" => "region.california",
  "us-NY" => "region.newYork",
  "canada" => "region.canada",
}.freeze

class RegionGenerator
  NORMALIZED = { "tracking" => "north-america.geojson.gz", "display" => "north-america-display.geojson.gz" }.freeze
  PRODUCTS = {
    "united-states" => { "tracking" => "censusTIGER", "display" => "censusCartographic" },
    "canada" => { "tracking" => "statcanDigital", "display" => "statcanCartographic" },
  }.freeze
  YEARS = { "censusTIGER" => "usYear", "censusCartographic" => "usDisplayYear",
            "statcanDigital" => "caYear", "statcanCartographic" => "caYear" }.freeze

  def self.geometry_file(id, purpose, shared: false)
    purpose == "tracking" && !shared ? "#{id}/tracking.twkb" : "#{id}/display/full.twkb"
  end

  def initialize(source: SOURCE, resources: RESOURCES)
    @source = source
    @resources = resources
    @regions_directory = File.join(resources, "Regions")
  end

  def run(release: File.join(@source, "release"))
    lock = JSON.parse(File.binread(File.join(release, "sources.lock.json")))
    # Keep the tracking catalog's order and names. The display product can have
    # a different vintage or order. Join the two by the stable subdivision ID.
    by_id = {}
    NORMALIZED.each do |purpose, filename|
      seen = {}
      features = Zlib::GzipReader.open(File.join(release, filename)) { |gz| JSON.parse(gz.read).fetch("features") }
      features.each do |feature|
        properties = feature.fetch("properties")
        id = properties.fetch("id")
        parent = properties.fetch("parentID")
        product = PRODUCTS.dig(parent, purpose)
        unless product && properties.fetch("source") == product && properties.fetch("kind") != "country"
          raise ArgumentError, "Expected a subdivision with the #{purpose} product for #{id}"
        end
        raise ArgumentError, "Duplicate #{purpose} region #{id}" if seen[id]
        seen[id] = true
        if purpose == "tracking"
          by_id[id] = { "properties" => properties, "boundaries" => {} }
        end
        node = by_id.fetch(id) { raise ArgumentError, "Unexpected display region #{id}" }
        keys = %w[id parentID isLoggable kind]
        raise ArgumentError, "Mismatched #{purpose} region #{id}" unless node.fetch("properties").slice(*keys) == properties.slice(*keys)
        node.fetch("boundaries")[purpose] = {
          "geometry" => feature.fetch("geometry"), "product" => product, "year" => lock.fetch(YEARS.fetch(product))
        }
      end
      raise ArgumentError, "Missing #{purpose} regions" unless by_id.keys.sort == seen.keys.sort
    end
    states, provinces = by_id.values.partition { |feature| feature.fetch("properties").fetch("parentID") == "united-states" }
    features = states + [country("canada", "Canada")] + provinces + [country("united-states", "United States")] + european_countries
    generate(features, aliases: JSON.parse(File.read(File.join(__dir__, "aliases.json"))))
  end

  def generate(features, aliases: {})
    manifest = features.map { |feature| manifest_entry(feature) }
    validate_hierarchy(manifest)
    by_id = manifest.to_h { |entry| [entry.fetch("id"), entry] }
    aliases.each_pair do |id, names|
      unless names.is_a?(Array) && names.all? { |name| name.is_a?(String) && !name.strip.empty? }
        raise ArgumentError, "Invalid search aliases for #{id}"
      end
      by_id.fetch(id)["aliases"] = names
    end

    FileUtils.mkdir_p(@resources)
    Dir.mktmpdir(".region-generator-", @resources) do |staging|
      staged_regions = File.join(staging, "Regions")
      staged_manifest = File.join(staging, "regions.json")
      FileUtils.mkdir(staged_regions)
      features.zip(manifest).each do |feature, entry|
        next unless entry["geometry"]
        written = []
        entry.fetch("geometry").each do |purpose, descriptor|
          file = descriptor.fetch("file")
          next if written.include?(file)
          written << file
          path = File.join(staged_regions, file)
          FileUtils.mkdir_p(File.dirname(path))
          boundary = feature.fetch("boundaries").fetch(purpose)
          File.binwrite(path, boundary["bytes"] || TinyWKB.encode(boundary.fetch("geometry")))
        end
      end
      RegionArtwork.generate(staged_regions, manifest)
      File.write(staged_manifest, JSON.pretty_generate(manifest) + "\n")
      transaction = FileTransaction.new
      transaction.replace(target: @regions_directory, staged: staged_regions)
      transaction.replace(target: File.join(@resources, "regions.json"), staged: staged_manifest)
      transaction.commit
    end

    files = Dir.glob("**/*.twkb", base: @regions_directory).size
    puts "Wrote #{files} geometry files and #{manifest.length} catalog nodes to #{@resources}"
    manifest
  end

  private

  def country(id, name)
    { "properties" => { "id" => id, "name" => name, "kind" => "country", "isLoggable" => false } }
  end

  # Pin the reviewed release as a unit. A changed seam can introduce a gap
  # even if each individual polygon still passes its displacement budget.
  EUROPE_LOCK = "3a08ab1c2060058ba5086d47442811575d3b6e6f0b762cd081a4cc1b42f1163d"
  EUROPE_IDS = %w[at be fr de ie it lu nl pt es ch gb].freeze

  def verified(path, sha)
    bytes = File.binread(path)
    raise ArgumentError, "Changed European input #{path}" unless Digest::SHA256.hexdigest(bytes) == sha
    bytes
  end

  def european_countries
    directory = File.join(@source, "europe")
    lock = JSON.parse(verified(File.join(directory, "sources.lock.json"), EUROPE_LOCK))
    raise "Unknown European release" unless lock.fetch("format") == 1 && lock.fetch("release") == "2026-11-18.0"
    verified(File.join(@source, "../europe.json"), lock.fetch("inputs"))
    verified(File.join(directory, "countries.geojson.gz"), lock.fetch("geojson"))
    members = lock.fetch("countries")
    raise "Incomplete Europe release" unless members.keys.sort == EUROPE_IDS.sort
    EUROPE_IDS.map do |id|
      member = members.fetch(id)
      cert = member.fetch("trackingAccuracy")
      tracking = member.fetch("geometry").fetch("tracking")
      unless cert.fetch("upperBoundMetres").zero? && cert.fetch("sha256") == tracking.fetch("sha256")
        raise "Uncertified tracking geometry for #{id}"
      end
      boundaries = member.fetch("geometry").transform_values do |area|
        file = area.fetch("file")
        { "file" => "europe/#{file}", "product" => "overture", "year" => 2026,
          "bytes" => verified(File.join(directory, file), area.fetch("sha256")) }
      end
      { "properties" => { "id" => id, "name" => member.fetch("name"), "kind" => "country", "isLoggable" => true },
        "boundaries" => boundaries }
    end
  end

  def manifest_entry(feature)
    properties = feature.fetch("properties")
    id = properties.fetch("id")
    unless id.is_a?(String) && id.match?(/\A[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*\z/) && id != "other"
      raise ArgumentError, "Invalid region ID #{id.inspect}"
    end
    name = properties.fetch("name")
    raise ArgumentError, "Missing region name for #{id}" unless name.is_a?(String) && !name.empty?
    parent_id = properties["parentID"]
    raise ArgumentError, "Invalid parent ID for #{id}" unless parent_id.nil? || parent_id.is_a?(String)
    kind = properties.fetch("kind")
    unless %w[state federalDistrict territory province country].include?(kind)
      raise ArgumentError, "Unknown region kind #{kind.inspect} for #{id}"
    end
    unless [true, false].include?(properties.fetch("isLoggable"))
      raise ArgumentError, "Invalid logging eligibility for #{id}"
    end
    entry = properties.slice("id", "name", "kind", "isLoggable", "parentID")
    key = LOCALIZATION_KEYS[id]
    entry["localizationKey"] = key if key
    if !entry.fetch("isLoggable")
      raise ArgumentError, "Only grouping countries may omit geometry" unless kind == "country"
      raise ArgumentError, "Country #{id} cannot carry geometry" if feature["boundaries"]
    else
      boundaries = feature["boundaries"] || {}
      raise ArgumentError, "Missing purpose for #{id}" unless boundaries.keys.sort == NORMALIZED.keys.sort
      entry["geometry"] = boundaries.to_h do |purpose, boundary|
        if kind == "country"
          raise ArgumentError, "Unknown country #{id}" unless EUROPE_IDS.include?(id) && parent_id.nil?
          shared = boundaries.fetch("tracking").fetch("file") == boundaries.fetch("display").fetch("file")
        else
          geometry = boundary.fetch("geometry")
          unless geometry && %w[Polygon MultiPolygon].include?(geometry["type"]) && !geometry.fetch("coordinates").empty?
            raise ArgumentError, "Missing #{purpose} polygon geometry for #{id}"
          end
          shared = false
        end
        file = RegionGenerator.geometry_file(id, purpose, shared: shared)
        descriptor = { "file" => file, "product" => boundary.fetch("product"), "year" => boundary.fetch("year") }
        [purpose, descriptor]
      end
    end
    entry
  end

  def validate_hierarchy(manifest)
    parents = {}
    manifest.each do |entry|
      id = entry.fetch("id")
      raise ArgumentError, "Duplicate region ID #{id}" if parents.key?(id)
      parents[id] = entry["parentID"]
    end
    parents.each_key do |id|
      seen = { id => true }
      ancestor = parents[id]
      while ancestor
        raise ArgumentError, "Missing parent #{ancestor} of #{id}" unless parents.key?(ancestor)
        raise ArgumentError, "Cyclic region hierarchy at #{ancestor}" if seen.key?(ancestor)
        seen[ancestor] = true
        ancestor = parents[ancestor]
      end
    end
  end
end

if __FILE__ == $PROGRAM_NAME
  require_relative "region_release"
  begin
    RegionRelease.new.run(ARGV)
  rescue StandardError => error
    warn error.message
    exit 1
  end
end
