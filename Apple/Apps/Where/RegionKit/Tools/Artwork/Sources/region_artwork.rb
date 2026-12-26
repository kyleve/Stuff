# frozen_string_literal: true

require "json"
require "open3"
require "tmpdir"
require_relative "../../Sources/tiny_wkb"

# Compile just the Foundation geometry sources. Generation works offline before
# there is a resource bundle, without resolving the app's package dependencies.
module RegionArtwork
  # The test selector reads the same list without having to evaluate Ruby.
  SOURCES = JSON.parse(File.read(File.join(__dir__, "../sources.json"))).freeze
  unless SOURCES.is_a?(Array) && !SOURCES.empty? && SOURCES.uniq == SOURCES &&
         SOURCES.all? { |file| file.is_a?(String) && file.match?(/\A[A-Za-z_][A-Za-z0-9_]*\.swift\z/) }
    raise ArgumentError, "Expected unique Swift filenames in Artwork/sources.json"
  end

  def self.compile(destination)
    sources = SOURCES.map { |file| File.join(__dir__, "../../../Sources", file) }
    system("swiftc", "-O", "-whole-module-optimization", *sources,
           File.join(__dir__, "ExportArtwork.swift"), "-o", destination, exception: true)
  end

  def self.generate(directory, manifest)
    entries = manifest.select { |entry| entry["geometry"] }
    return if entries.empty?

    Dir.mktmpdir("region-artwork") do |temp|
      executable = File.join(temp, "export")
      compile(executable)
      output, status = Open3.capture2(executable, directory, *entries.map { |entry| entry.fetch("id") })
      raise "Artwork export failed (#{status})" unless status.success?
      artwork = JSON.parse(output)
      entries.each do |entry|
        id = entry.fetch("id")
        result = artwork.fetch(id)
        # All three sizes usually share the same unsimplified extent.
        frames = result.group_by { |_name, drawing| drawing.fetch("projection") }
        entry["artwork"] = frames.map do |projection, sizes|
          { "sizes" => sizes.map(&:first), "projection" => projection }
        end
        result.each do |name, drawing|
          raise "Invalid artwork name #{name}" unless name.match?(/\A[a-z]+(?:-[a-z]+)*\z/) && name != "full"
          path = File.join(directory, id, "display", "#{name}.twkb")
          File.binwrite(path, TinyWKB.encode("type" => "MultiPolygon", "coordinates" => drawing.fetch("polygons")))
        end
      end
    end
  end
end
