# frozen_string_literal: true

require 'open3'
require 'prism'
require 'tsort'
require_relative '../repository'

# Inspect every literal require_relative, including calls inside guarded code.
# General require and load use Ruby's load path or runtime values instead.
module RubyImports
  class Error < StandardError; end

  class Imports < Prism::Visitor
    attr_reader :calls

    def initialize(file)
      super()
      @file = file
      @calls = {}
    end

    def visit_call_node(node)
      if node.name == :require_relative && kernel_call?(node.receiver)
        line = node.message_loc.start_line
        arguments = node.arguments&.arguments || []
        unless arguments.length == 1 && arguments.first.is_a?(Prism::StringNode)
          raise Error, "#{@file}:#{line}: require_relative needs a literal path"
        end
        @calls[arguments.first.unescaped] ||= line
      end
      super
    end

    private

    def kernel_call?(receiver)
      case receiver
      when nil, Prism::SelfNode then true
      when Prism::ConstantReadNode then receiver.name == :Kernel
      when Prism::ConstantPathNode then receiver.parent.nil? && receiver.name == :Kernel
      else false
      end
    end
  end

  def self.ruby?(path, prefix)
    path.end_with?('.rb', '.gemspec') ||
      %w[Gemfile Fastfile Rakefile].include?(File.basename(path)) ||
      prefix.match?(%r{\A\#![ \t]*(?:\S*/)?(?:env\s+(?:-S\s+)?)?ruby[\d.]*(?:\s|\z)})
  end

  def self.inventory(root)
    files, error, status = Open3.capture3(
      'git', 'ls-files', '-z', '--cached', '--others', '--exclude-standard', chdir: root
    )
    raise Error, "Could not list checkout files: #{error}" unless status.success?

    files.split("\0").sort.filter_map do |file|
      path = File.join(root, file)
      if File.file?(path)
        next unless ruby?(file, File.binread(path, 256).to_s)

        raise Error, "#{file}: linked Ruby input" unless File.realpath(path) == path
      else
        # A missing extensionless command has no shebang left to read on disk.
        original, = Open3.capture3('git', 'show', ":#{file}", chdir: root)
        next unless ruby?(file, original.b)

        raise Error, "#{file}: missing or linked Ruby input"
      end
      [path, file]
    end.to_h
  end

  def self.imports(path, file, files)
    result = Prism.parse_file(path)
    if (error = result.errors.first)
      raise Error, "#{file}:#{error.location.start_line}: #{error.message}"
    end

    visitor = Imports.new(file)
    visitor.visit(result.value)
    visitor.calls.to_h do |name, line|
      base = File.expand_path(name, File.dirname(path))
      # Scripts without an extension can import Ruby but require_relative
      # still looks for a .rb file, even when a script has the same name.
      target = files[name.end_with?('.rb') ? base : "#{base}.rb"]
      raise Error, "#{file}:#{line}: unresolved require_relative #{name.inspect}" unless target

      [target, line]
    end
  end

  def self.check(root)
    files = inventory(File.realpath(root))
    edges = files.to_h { |path, file| [file, imports(path, file, files)] }
    children = ->(file, &block) { edges.fetch(file).each_key(&block) }
    TSort.each_strongly_connected_component(edges.method(:each_key), children) do |group|
      next if group.one? && !edges.fetch(group.first).key?(group.first)

      # TSort supplies component membership, not a sequence of real edges.
      # Following in-component imports must eventually revisit a caller.
      trail = []
      caller = group.min
      until (start = trail.index(caller))
        trail << caller
        caller = edges.fetch(caller).keys.find { |target| group.include?(target) }
      end
      cycle = (trail.drop(start) + [caller]).each_cons(2).map do |from, to|
        "#{from}:#{edges.fetch(from).fetch(to)} -> #{to}"
      end
      raise Error, "Ruby import cycle\n#{cycle.join("\n")}"
    end
    edges
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    imports = RubyImports.check(Repository.root(__FILE__))
    puts "Checked #{imports.size} Ruby files and #{imports.values.sum(&:size)} relative imports."
  rescue RubyImports::Error, SystemCallError, ArgumentError => e
    abort e.message
  end
end
