# Small Tool subclasses shared by the tests.
module TestTools
  # Returns "echo <word>" and records every input it receives.
  class Echo < TinyAgent::Tool
    attr_reader :inputs

    def initialize
      @inputs = []
    end

    def name
      "echo"
    end

    def description
      "Returns its input."
    end

    def input_schema
      {type: "object", properties: {word: {type: "string"}}}
    end

    def call(input)
      inputs << input
      "echo #{input[:word]}"
    end
  end

  # Always raises.
  class Boom < TinyAgent::Tool
    def name
      "boom"
    end

    def description
      "Always fails."
    end

    def input_schema
      {type: "object", properties: {}}
    end

    def call(_input)
      raise "kaboom"
    end
  end
end
