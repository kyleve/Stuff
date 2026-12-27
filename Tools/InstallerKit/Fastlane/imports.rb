# frozen_string_literal: true

require 'open3'
require 'prism'
require 'shellwords'
require 'tsort'
require_relative 'checkout'

# Resolve checkout imports from syntax alone. Do not boot Bundler, load a
# gemspec or execute a branch to find out which files it would require.
module RubyImports
  class Error < StandardError; end

  FASTLANE = 'Tools/InstallerKit/Fastlane'
  LIBRARY = "#{FASTLANE}/lib/"
  GEM_NAME = 'stuff_signing'
  FASTFILE = 'fastlane/Fastfile'

  def self.fastlane_source?(file)
    case file
    when 'Gemfile', FASTFILE, "#{FASTLANE}/#{GEM_NAME}.gemspec",
         "#{FASTLANE}/checkout.rb", "#{FASTLANE}/imports.rb", "#{FASTLANE}/run_tests.rb"
      true
    else
      file.end_with?('.rb') && file.start_with?(LIBRARY, "#{FASTLANE}/test/")
    end
  end

  class Imports < Prism::Visitor
    attr_reader :edges

    def initialize(root, file, files)
      super()
      @root = root
      @file = file
      @files = files
      @library = file.start_with?(LIBRARY)
      @strict = @library || file == FASTFILE
      @edges = {}
    end

    def visit_call_node(node)
      if kernel_call?(node.receiver) || node.name == :autoload
        inspect_import(node)
      end
      super
    end

    private

    def inspect_import(node)
      method = node.name
      return unless %i[require_relative require load autoload import import_from_git fastlane_require].include?(method)

      line = node.message_loc.start_line
      if @strict && !%i[require require_relative].include?(method)
        raise Error, "#{@file}:#{line}: use literal require or require_relative instead of #{method}"
      end
      args = node.arguments&.arguments || []
      argument = args[method == :autoload ? 1 : 0]
      if !argument.is_a?(Prism::StringNode) || (args.size != 1 && %i[require_relative require].include?(method))
        return if !@strict && method != :require_relative

        raise Error, "#{@file}:#{line}: #{method} needs a literal path"
      end

      name = argument.unescaped
      target = resolve(method, name, line)
      return unless target

      if @library && !target.start_with?(LIBRARY)
        raise Error, "#{@file}:#{line}: #{GEM_NAME} cannot load checkout file #{target}"
      end
      if !@library && target.start_with?(LIBRARY) && !(method == :require && name == GEM_NAME)
        raise Error, "#{@file}:#{line}: use require '#{GEM_NAME}' instead of importing #{target}"
      end
      @edges[target] ||= line
    end

    def resolve(method, name, line)
      if method == :require_relative
        directory = File.dirname(File.join(@root, @file))
        return lookup(directory, name, exact: true) || raise(Error, "#{@file}:#{line}: unresolved #{method} #{name.inspect}")
      end

      # Bundler exposes all of lib, including a new top-level helper. Resolve
      # those names before treating a literal import as an external dependency.
      target = lookup(File.join(@root, LIBRARY), name)
      return target if target && (@library || target.start_with?(LIBRARY))
      if name.match?(%r{\A#{GEM_NAME}(?:\.rb\z|/|\z)}i)
        raise Error, "#{@file}:#{line}: unresolved #{method} #{name.inspect}"
      end

      target = lookup(@root, name)
      # A different import syntax cannot authorize a private dependency.
      return target if target && @library != target.start_with?(LIBRARY)

      if @strict && (target || name.start_with?('/', './', '../'))
        raise Error, "#{@file}:#{line}: use require_relative for checkout files"
      end
      nil
    end

    def lookup(directory, name, exact: false)
      # A same-named extensionless script cannot satisfy a Ruby require.
      path = File.expand_path(name.end_with?('.rb') ? name : "#{name}.rb", directory)
      file = @files[path.downcase]
      # Relative imports must also work on a case-sensitive checkout.
      return if exact && file && File.join(@root, file) != path

      file
    end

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
    return true if path.end_with?('.rb', '.gemspec') || %w[Gemfile Fastfile Rakefile].include?(File.basename(path))
    return false unless prefix.start_with?('#!')

    # env -S can put options, assignments and quotes before the interpreter.
    # Stop at the command so an argument named ruby does not classify a script.
    program, arguments = prefix.lines.first.delete_prefix('#!').split(nil, 2)
    if program && File.basename(program) == 'env'
      words = Shellwords.split(arguments.to_s.sub(/\A(?:-S|--split-string=)/, ''))
      while (program = words.shift)
        if %w[-u -C -P --unset --chdir].include?(program)
          words.shift
        elsif !program.start_with?('-') && !program.match?(/\A\w+=/)
          break
        end
      end
    end
    program && File.basename(program).match?(/\Aruby[\d.]*\z/)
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
      raise Error, "#{file}: Ruby is reserved for Fastlane and its tests" unless fastlane_source?(file)

      [path, file]
    end.to_h
  end

  def self.imports(root, path, file, files)
    result = Prism.parse_file(path)
    if (error = result.errors.first)
      raise Error, "#{file}:#{error.location.start_line}: #{error.message}"
    end

    visitor = Imports.new(root, file, files)
    visitor.visit(result.value)
    visitor.edges
  end

  def self.check(root)
    root = File.realpath(root)
    files = inventory(root)
    # macOS can load a differently capitalized path to the same private file.
    lookup = files.transform_keys(&:downcase)
    edges = files.to_h { |path, file| [file, imports(root, path, file, lookup)] }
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
    puts "Checked #{imports.size} Ruby files and #{imports.values.sum(&:size)} local imports."
  rescue RubyImports::Error, SystemCallError, ArgumentError => e
    abort e.message
  end
end
