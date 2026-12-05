#!/usr/bin/env ruby
# frozen_string_literal: true

require "digest"
require "json"
require "open3"
require "optparse"
require "pathname"
require "set"
require "tmpdir"

# Orchestrate the repository upgrader and independently verify its output. Manifest
# transformations belong exclusively in Where/Tools/upgrade-backup.rb.
class UpgradeAndVerify
  PRESERVED_COLLECTIONS = %w[
    samples evidence manualDays dismissedIssues trackedRegions
    recordingDeviceProfiles recordingDeviceRemovals assets
    plannedStayRecords homeRegionRecords sampleAttributionRevisions
  ].freeze

  def initialize(argv)
    @options = { force: false }
    parser = OptionParser.new do |options|
      options.banner = "Usage: ruby upgrade_and_verify.rb INPUT [OUTPUT] [options]"
      options.on("--source-profile FILE", "Original installation profile or selection JSON") do |path|
        @source_profile_path = File.expand_path(path)
      end
      options.on("--device-models FILE", "Hardware identifiers keyed by installation UUID") do |path|
        @device_models_path = File.expand_path(path)
      end
      options.on("--force", "Replace an existing output archive") { @options[:force] = true }
      options.on("-h", "--help", "Show this help") do
        puts options
        exit
      end
    end
    arguments = parser.parse(argv)
    raise OptionParser::MissingArgument, "INPUT" if arguments.empty?
    raise OptionParser::InvalidArgument, "too many paths" if arguments.length > 2

    @input = File.expand_path(arguments.fetch(0))
    @output = File.expand_path(arguments[1] || default_output(@input))
    @repo_root = Pathname.new(__dir__).join("../../../..").expand_path.to_s
    @upgrader = File.join(@repo_root, "Where/Tools/upgrade-backup.rb")
  end

  def run
    validate_paths!
    source_manifest = read_manifest(@input)
    source_version = integer_format_version(source_manifest, "source")
    # Compare every surviving choice, including order, appearance and author.
    # Only the retired picker entries may disappear. The upgrader still receives
    # the untouched archive and must reject any explicit EU history.
    retired = %w[european-union europeanUnion]
    source_manifest["trackedRegions"]&.delete_if { |id| retired.include?(id) }
    source_manifest["primaryRegions"]&.delete_if { |row| retired.include?(row["region"]) }
    expected_counts = expected_counts(source_manifest)

    Dir.mktmpdir("where-backup-upgrade") do |work_directory|
      input_zip = if File.directory?(@input)
        zip_path = File.join(work_directory, "input.zip")
        run_command!("zip", "-q", "-r", zip_path, ".", chdir: @input)
        zip_path
      else
        @input
      end

      mapping = @source_profile_path ? ["--source-profile", @source_profile_path] : []
      mapping += ["--device-models", @device_models_path] if @device_models_path
      run_command!(
        "mise", "exec", "--", "ruby", @upgrader, input_zip, @output, *mapping,
        chdir: @repo_root,
      )
      verify_asset_bytes!(input_zip, @output, source_manifest)
    end

    run_command!("unzip", "-tq", @output)
    upgraded_manifest = read_manifest(@output)
    destination_version = integer_format_version(upgraded_manifest, "upgraded")
    current_version = upgrader_current_version
    fail_with("upgraded format is v#{destination_version}; expected v#{current_version}") unless destination_version == current_version
    profile = JSON.parse(File.read(@source_profile_path)) if @source_profile_path
    if profile && added_source_profile?(profile, source_manifest, upgraded_manifest)
      expected_counts["recordingDeviceProfiles"] += 1
    end
    models = @device_models_path ? JSON.parse(File.read(@device_models_path)) : {}
    verify_names!(source_manifest, upgraded_manifest, models)
    verify_portable_records!(source_manifest, upgraded_manifest, profile) if source_version >= 9
    verify_counts!(upgraded_manifest, expected_counts)
    Dir.mktmpdir("where-backup-verification") do |work_directory|
      configuration_path = File.join(work_directory, "configuration.json")
      File.write(
        configuration_path,
        JSON.pretty_generate(verification_configuration(upgraded_manifest)) + "\n",
      )
      run_swift_verification!(configuration_path)
    end

    puts "Verified Where backup v#{source_version} -> v#{destination_version}"
    puts "Output: #{@output}"
    puts "Counts: #{expected_counts.map { |key, count| "#{key}=#{count}" }.join(", ")}"
  end

  private

  def default_output(input)
    "#{input.sub(/\.zip\z/i, "")}-upgraded.zip"
  end

  def validate_paths!
    fail_with("input not found: #{@input}") unless File.exist?(@input)
    fail_with("upgrade script not found: #{@upgrader}") unless File.file?(@upgrader)
    fail_with("input and output resolve to the same path") if @input == @output
    fail_with("output already exists: #{@output} (pass --force only with approval)") if File.exist?(@output) && !@options[:force]
    fail_with("output directory not found: #{File.dirname(@output)}") unless File.directory?(File.dirname(@output))
  end

  def read_manifest(path)
    contents = if File.directory?(path)
      manifest_path = File.join(path, "manifest.json")
      fail_with("manifest.json not found in backup directory: #{path}") unless File.file?(manifest_path)
      File.read(manifest_path)
    else
      stdout, stderr, status = Open3.capture3("unzip", "-p", path, "manifest.json")
      fail_with("could not read manifest.json from #{path}: #{stderr.strip}") unless status.success? && !stdout.empty?
      stdout
    end
    JSON.parse(contents)
  rescue JSON::ParserError => error
    fail_with("invalid manifest JSON in #{path}: #{error.message}")
  end

  def verify_asset_bytes!(input, output, manifest)
    manifest.fetch("assets", []).map { |entry| entry.fetch("filename") }.uniq.each do |name|
      # Info-ZIP uses wildcard patterns even when called without a shell.
      literal = name.gsub(/[\\*?\[\]]/) { |character| "\\#{character}" }
      digests = [input, output].map do |archive|
        digest = Digest::SHA256.new
        IO.popen(["unzip", "-p", archive, literal], "rb") do |contents|
          while (chunk = contents.read(64 * 1024))
            digest.update(chunk)
          end
        end
        fail_with("could not read evidence asset #{name}") unless $?.success?
        digest.hexdigest
      end
      fail_with("evidence asset bytes changed for #{name}") unless digests.first == digests.last
    end
  end

  def integer_format_version(manifest, label)
    version = manifest["formatVersion"]
    fail_with("#{label} manifest formatVersion must be an integer") unless version.is_a?(Integer)
    version
  end

  def expected_counts(manifest)
    counts = PRESERVED_COLLECTIONS.to_h do |key|
      value = manifest.fetch(key, [])
      fail_with("source manifest #{key} must be an array") unless value.is_a?(Array)
      [key, value.length]
    end
    primary_regions = manifest.fetch("primaryRegions", manifest.fetch("trackedRegions", []))
    fail_with("source manifest primaryRegions must be an array") unless primary_regions.is_a?(Array)
    counts.merge("primaryRegions" => primary_regions.length)
  end

  ACTION_FIELDS = {
    "evidence" => "addedByDeviceID", "manualDays" => "changedByDeviceID",
    "dismissedIssues" => "dismissedByDeviceID", "plannedStayRecords" => "changedByDeviceID",
    "homeRegionRecords" => "changedByDeviceID", "primaryRegions" => "changedByDeviceID",
    "sampleAttributionRevisions" => "changedByDeviceID",
  }.freeze

  def role_field(table, row)
    return ACTION_FIELDS.fetch(table) unless table == "samples"
    row.fetch("source").keys.intersect?(%w[manual evidenceImplied]) ? "assertedByDeviceID" : "recordingDeviceID"
  end

  def original_rows(source, table)
    return source.fetch(table, []) if table != "primaryRegions" || source.key?(table)
    # The oldest archives carry primary region selection as an ordered list of IDs.
    source.fetch("trackedRegions", []).map { |id| { "region" => id } }
  end

  # Count a full profile when it supplied a missing role or the target of an older name. An ID-only
  # selection can legitimately refer to an installation whose profile hasn't synced.
  def added_source_profile?(profile, source, result)
    return false if profile.keys == ["id"]
    selected = profile.fetch("id").downcase
    return false if source.fetch("recordingDeviceProfiles", []).any? { |item| item.fetch("id").downcase == selected }
    used = (ACTION_FIELDS.keys + ["samples"]).any? do |table|
      restored = result.fetch(table)
      original_rows(source, table).each_with_index.any? do |row, index|
        key = role_field(table, row)
        row[key].nil? && restored[index] && restored[index][key]&.downcase == selected
      end
    end
    names_device = source.fetch("recordingDeviceMetadataChanges", []).any? { |event| event.fetch("deviceID").downcase == selected }
    return false unless used || names_device
    unless result.fetch("recordingDeviceProfiles").any? { |row| profile.all? { |field, value| row[field] == value } }
      fail_with("upgraded archive does not contain the supplied source profile")
    end
    true
  end

  def action_group(table, row, index)
    return ["evidence", row.dig("source", "evidenceImplied", "id").downcase] if table == "samples" && row.fetch("source").key?("evidenceImplied")
    return [table, index] if %w[manualDays primaryRegions dismissedIssues].include?(table)
    [table, row.fetch("id").downcase]
  end

  # Independently identify the admissible original devices for each backfill.
  def source_authors(source, profile)
    known = source.fetch("recordingDeviceProfiles").map { |row| row.fetch("id").downcase }.to_set
    { "recordingDeviceMetadataChanges" => "changedByDeviceID", "recordingDeviceRemovals" => "removedByDeviceID" }.each do |table, actor|
      source.fetch(table, []).each { |row| known << row.fetch("deviceID").downcase << row.fetch(actor).downcase }
    end
    groups = {}
    (ACTION_FIELDS.keys + ["samples"]).each do |table|
      source.fetch(table).each_with_index do |row, index|
        known << row["recordingDeviceID"].downcase if table == "samples" && row["recordingDeviceID"]
        actor = row[role_field(table, row)]
        next unless actor
        groups[action_group(table, row, index)] = actor.downcase
        known << actor.downcase
      end
    end
    [groups, profile ? profile.fetch("id").downcase : (known.first if known.one?)]
  end

  # A v9+ record is already portable. Its existing keys, values and position must
  # survive exactly. Remove only a verified addition to a previously missing role.
  def verify_portable_records!(source, result, profile)
    obsolete = %w[formatVersion recordingDevices recordingDeviceCheckIns recordingPolicyChanges recordingDeviceMetadataChanges recordingDeviceProfiles]
    expected = source.except(*obsolete)
    restored = result.except(*obsolete)

    groups, selected = source_authors(source, profile)
    (ACTION_FIELDS.keys + ["samples"]).each do |table|
      originals = source.fetch(table)
      restored[table] = result.fetch(table).map.with_index do |row, index|
        original = originals[index]
        fail_with("unexpected #{table} row") unless original
        key = role_field(table, original)
        next row if !original[key].nil? || source.fetch("formatVersion") >= 11
        # v9 already required both GPS capture and correction authors.
        next row if table == "sampleAttributionRevisions" || key == "recordingDeviceID"
        author = groups[action_group(table, original, index)]
        if table == "samples" && original.fetch("source").key?("manual")
          author ||= original["recordingDeviceID"]&.downcase
        end
        author ||= selected
        unless author && row[key].is_a?(String) && row[key].downcase == author
          fail_with("upgraded #{table}.#{key} differs from its original installation")
        end
        original.key?(key) ? row.merge(key => nil) : row.except(key)
      end
    end
    fail_with("original v9+ manifest values changed during upgrade") unless restored == expected
  end

  def verify_names!(source, result, models)
    fail_with("upgraded archive contains obsolete device metadata") if result.key?("recordingDeviceMetadataChanges")
    originals = source.fetch("recordingDeviceProfiles", []).to_h { |row| [row.fetch("id").downcase, row] }
    restored_ids = result.fetch("recordingDeviceProfiles").map { |row| row.fetch("id").downcase }
    fail_with("upgraded archive lost a device profile") unless (originals.keys - restored_ids).empty?
    events = source.fetch("recordingDeviceMetadataChanges", []).group_by { |row| row.fetch("deviceID").downcase }
    supplied = models.transform_keys(&:downcase)
    result.fetch("recordingDeviceProfiles").each do |profile|
      id = profile.fetch("id").downcase
      original = originals[id] || {}
      if source.fetch("formatVersion") >= 7 && originals.key?(id) &&
         original.except("nickname", "hardwareModelIdentifier") != profile.except("nickname", "hardwareModelIdentifier")
        fail_with("device registration changed during upgrade")
      end
      history = events.fetch(id, [])
      nicknames = history.select { |row| row.fetch("payload", row)["field"] == "nickname" }
      latest = nicknames.max_by { |row| [row.fetch("revision"), row.fetch("id").downcase] }
      expected_name = latest ? latest.fetch("payload", latest)["nickname"] : original["nickname"]
      model = history.find { |row| row.dig("payload", "field") == "hardwareModelIdentifier" }
      expected_model = original["hardwareModelIdentifier"] || model&.dig("payload", "hardwareModelIdentifier") || supplied[id.delete_prefix("store://devices/")]
      unless profile["nickname"] == expected_name && profile["hardwareModelIdentifier"] == expected_model
        fail_with("upgraded profile lost the selected model or nickname")
      end
    end
  end

  def verify_counts!(manifest, expected_counts)
    expected_counts.each do |key, expected|
      value = manifest[key]
      fail_with("upgraded manifest is missing array #{key}") unless value.is_a?(Array)
      fail_with("#{key} count changed from #{expected} to #{value.length}") unless value.length == expected
    end
  end

  def upgrader_current_version
    match = File.read(@upgrader).match(/^CURRENT_FORMAT_VERSION = (\d+)$/)
    fail_with("could not determine current format version from #{@upgrader}") unless match
    match[1].to_i
  end

  def verification_configuration(manifest)
    {
      backupPath: @output,
      samplesCount: manifest.fetch("samples").length,
      evidenceCount: manifest.fetch("evidence").length,
      manualDaysCount: manifest.fetch("manualDays").length,
      dismissedIssuesCount: manifest.fetch("dismissedIssues").length,
      trackedRegionsCount: manifest.fetch("trackedRegions").length,
      primaryRegionsCount: manifest.fetch("primaryRegions").length,
      deviceProfilesCount: manifest.fetch("recordingDeviceProfiles").length,
      deviceRemovalsCount: manifest.fetch("recordingDeviceRemovals").length,
      plannedStayRecordsCount: manifest.fetch("plannedStayRecords").length,
      homeRegionRecordsCount: manifest.fetch("homeRegionRecords").length,
      sampleAttributionRevisionsCount: manifest.fetch("sampleAttributionRevisions").length,
      assetsCount: manifest.fetch("assets").length,
    }
  end

  def run_swift_verification!(configuration_path)
    run_command!(
      "./test", "--only",
      "WhereCoreTests/BackupServiceTests/upgradedBackupDecodesAndLoadsAssets()",
      chdir: @repo_root,
      environment: {
        "TEST_RUNNER_WHERE_BACKUP_VERIFICATION_CONFIG" => configuration_path,
      },
    )
  end

  def run_command!(*command, chdir: nil, environment: {})
    success = if chdir
      Dir.chdir(chdir) { system(environment, *command) }
    else
      system(environment, *command)
    end
    fail_with("command failed: #{command.join(" ")}") unless success
  end

  def fail_with(message)
    raise RuntimeError, message
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    UpgradeAndVerify.new(ARGV).run
  rescue OptionParser::ParseError, RuntimeError => error
    warn "error: #{error.message}"
    exit 1
  end
end
