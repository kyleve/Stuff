# frozen_string_literal: true

require "json"
require "prism"

# Record the syntax only. Resolve every target against the inventory, never
# against the load path of the process running this parser.
class RubyLoads < Prism::Visitor
  attr_reader :calls

  def initialize(path)
    super()
    @path = path
    @calls = []
  end

  def visit_call_node(node)
    if %i[require require_relative load].include?(node.name) &&
       (!node.receiver || %w[self Kernel ::Kernel].include?(node.receiver.slice))
      argument = node.arguments&.arguments&.first
      if argument.is_a?(Prism::StringNode)
        @calls << [node.name, argument.unescaped]
      elsif !discovery?(node, argument)
        @calls << ["dynamic Ruby #{node.name}", nil]
      end
    end
    super
  end

  private

  def discovery?(node, argument)
    %w[Tools/Testing/Sources/tool_tests.rb Tools/Testing/ToolRunner/Sources/tool_tests.rb].include?(@path) &&
      node.name == :require &&
      argument.is_a?(Prism::LocalVariableReadNode) && argument.name == :file
  end
end

if $PROGRAM_NAME == __FILE__
  loads = JSON.parse($stdin.read).to_h do |path, source|
    result = Prism.parse(source)
    next [path, [["cannot parse Ruby loads", nil]]] unless result.success?

    visitor = RubyLoads.new(path)
    visitor.visit(result.value)
    [path, visitor.calls]
  end
  puts JSON.generate(loads)
end
