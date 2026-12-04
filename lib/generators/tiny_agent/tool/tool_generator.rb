require "rails/generators"

module TinyAgent
  module Generators
    # Creates a Tool subclass and its test in a Rails app:
    #
    #   bin/rails generate tiny_agent:tool get_category_total
    #   bin/rails generate tiny_agent:tool get_category_total \
    #     --description "Total spent in one category." --params category_id:integer:required
    #
    # Whatever is not given as an option is asked in the terminal. Without a
    # terminal (a script, CI) nothing is asked and placeholders are used.
    #
    # Only rails generate loads this file, so tiny_agent itself never needs Rails.
    class ToolGenerator < Rails::Generators::NamedBase
      TYPES = %w[string integer number boolean]
      PARAM_NAME = /\A[a-z_][a-z0-9_]*\z/

      source_root File.expand_path("templates", __dir__)

      class_option :description, type: :string, desc: "What the model reads about the tool"
      class_option :params, type: :array, desc: "Parameters as name:type or name:type:required"
      class_option :module, type: :string, default: "Tools", desc: "Module that holds the app's tools"

      def collect_answers
        @tool_description = options[:description] || ask_description
        @parameters = options[:params] ? parse_params(options[:params]) : ask_parameters
      end

      def create_tool_file
        template "tool.rb.tt", File.join("app/models", tool_module.underscore, "#{file_name}.rb")
      end

      def create_test_file
        template "tool_test.rb.tt", File.join("test/models", tool_module.underscore, "#{file_name}_test.rb")
      end

      private

      attr_reader :tool_description, :parameters

      def tool_module
        options[:module]
      end

      def interactive?
        $stdin.tty?
      end

      # An empty answer, or the input ending, also gives the placeholder.
      def ask_description
        placeholder = "TODO: describe what #{file_name} does."
        return placeholder unless interactive?

        answer = ask("Description (what the model reads):").to_s.strip
        answer.empty? ? placeholder : answer
      end

      def ask_parameters
        return [] unless interactive?

        asked = []
        while yes?("Add a parameter? (y/n)")
          name = ask("  Name:")
          check_param_name!(name)
          type = ask("  Type:", limited_to: TYPES)
          asked << {name:, type:, required: yes?("  Required? (y/n)")}
        end
        asked
      end

      def parse_params(specs)
        specs.map do |spec|
          name, type, flag = spec.split(":")
          check_param_name!(name)
          unless TYPES.include?(type)
            raise Thor::Error, "unknown type #{type.inspect} in #{spec.inspect}; use one of: #{TYPES.join(", ")}"
          end
          {name:, type:, required: flag == "required"}
        end
      end

      def check_param_name!(name)
        return if PARAM_NAME.match?(name.to_s)
        raise Thor::Error, "parameter name #{name.inspect} must be snake_case, like category_id"
      end

      # The input_schema hash as Ruby source, on one line like:
      #   {type: "object", properties: {id: {type: "integer"}}, required: ["id"]}
      def input_schema_source
        properties = parameters.map { |param| %(#{param[:name]}: {type: "#{param[:type]}"}) }.join(", ")
        required = parameters.select { |param| param[:required] }.map { |param| %("#{param[:name]}") }
        source = %({type: "object", properties: {#{properties}})
        source += %(, required: [#{required.join(", ")}]) if required.any?
        "#{source}}"
      end

      def parameter_names
        parameters.map { |param| ":#{param[:name]}" }.join(", ")
      end
    end
  end
end
