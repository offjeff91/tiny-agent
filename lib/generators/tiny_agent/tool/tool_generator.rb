require "rails/generators"

module TinyAgent
  module Generators
    # Creates a Tool subclass and its test in a Rails app:
    #
    #   bin/rails generate tiny_agent:tool get_category_total
    #   bin/rails generate tiny_agent:tool get_category_total \
    #     --description "Total spent in one category." \
    #     --params "category_id:integer:required:Id returned by find_category" "note:string"
    #
    # Each parameter is name:type[:required][:description]. Leave the third
    # part empty to give a description to an optional parameter:
    # "note:string::Free text". The description may contain colons.
    #
    # The tool goes to app/models/tools/, the Tools module where tiny_agent
    # looks for tools by convention.
    #
    # Whatever is not given as an option is asked in the terminal. Without a
    # terminal (a script, CI) nothing is asked and placeholders are used.
    #
    # Only rails generate loads this file, so tiny_agent itself never needs Rails.
    class ToolGenerator < Rails::Generators::NamedBase
      TYPES = %w[string integer number boolean]
      PARAM_NAME = /\A[a-z_][a-z0-9_]*\z/

      source_root File.expand_path("templates", __dir__)

      desc "Creates a TinyAgent::Tool in app/models/tools/ and its test. " \
        "Asks in the terminal for the description and parameters not given as options."

      class_option :description, type: :string, desc: "What the model reads about the tool"
      class_option :params, type: :array, desc: "Parameters as name:type[:required][:description]"

      def collect_answers
        @tool_description = options[:description] || ask_description
        @parameters = options[:params] ? parse_params(options[:params]) : ask_parameters
      end

      def create_tool_file
        template "tool.rb.tt", File.join("app/models/tools", "#{file_name}.rb")
      end

      def create_test_file
        template "tool_test.rb.tt", File.join("test/models/tools", "#{file_name}_test.rb")
      end

      private

      attr_reader :tool_description, :parameters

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
          description = ask("  Description (optional):").to_s.strip
          asked << {name:, type:, description:, required: yes?("  Required? (y/n)")}
        end
        asked
      end

      def parse_params(specs)
        specs.map do |spec|
          name, type, flag, description = spec.split(":", 4)
          check_param_name!(name)
          unless TYPES.include?(type)
            raise Thor::Error, "unknown type #{type.inspect} in #{spec.inspect}; use one of: #{TYPES.join(", ")}"
          end
          unless [nil, "", "required"].include?(flag)
            raise Thor::Error, "third part of #{spec.inspect} must be required or empty, not #{flag.inspect}"
          end
          {name:, type:, description: description.to_s.strip, required: flag == "required"}
        end
      end

      def check_param_name!(name)
        return if PARAM_NAME.match?(name.to_s)
        raise Thor::Error, "parameter name #{name.inspect} must be snake_case, like category_id"
      end

      # The input_schema hash as Ruby source, on one line like:
      #   {type: "object", properties: {id: {type: "integer", description: "..."}}, required: ["id"]}
      def input_schema_source
        properties = parameters.map { |param| "#{param[:name]}: #{property_source(param)}" }.join(", ")
        required = parameters.select { |param| param[:required] }.map { |param| %("#{param[:name]}") }
        source = %({type: "object", properties: {#{properties}})
        source += %(, required: [#{required.join(", ")}]) if required.any?
        "#{source}}"
      end

      # A parameter without a description leaves the key out.
      def property_source(param)
        return %({type: "#{param[:type]}"}) if param[:description].empty?
        %({type: "#{param[:type]}", description: #{param[:description].inspect}})
      end

      def parameter_names
        parameters.map { |param| ":#{param[:name]}" }.join(", ")
      end
    end
  end
end
