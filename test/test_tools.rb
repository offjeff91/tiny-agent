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

    def read_only? = true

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

    def read_only? = true

    def call(_input)
      raise "kaboom"
    end
  end
end

# Small tools that write, kept apart so TestTools stays the read-only set
# the older tests offer the model.
module WriteTools
  # Deletes a note of its owner's. owners maps each note id to its owner,
  # and can change between a proposal and its confirmation.
  class DeleteNote < TinyAgent::Tool
    attr_reader :owners, :deleted

    def initialize(owners = {1 => "ana"})
      @owners = owners
      @deleted = []
    end

    def name = "delete_note"

    def description = "Deletes one of the user's notes."

    def input_schema = {type: "object", properties: {id: {type: "integer"}}, required: ["id"]}

    def owns?(input, owner:) = owners[input[:id]] == owner

    def call(input, owner:)
      deleted << input
      "deleted note #{input[:id]}"
    end
  end

  # Says nothing about reading or writing, and records every call.
  class Undeclared < TinyAgent::Tool
    attr_reader :calls

    def initialize
      @calls = []
    end

    def name = "undeclared"

    def description = "Does something."

    def input_schema = {type: "object", properties: {}}

    def call(input, **)
      calls << input
      "done"
    end
  end
end
