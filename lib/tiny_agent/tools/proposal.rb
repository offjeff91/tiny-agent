require "json"
require "securerandom"

module TinyAgent
  # A write the model asked for, made in owner's name. Nothing has run: the
  # app shows it, and runs it with Confirmation once the user confirms.
  Proposal = Data.define(:id, :owner, :tool, :input, :tool_call_id) do
    def initialize(owner:, tool:, input:, tool_call_id:, id: "p_#{SecureRandom.hex(8)}")
      super
    end

    # What the model reads in place of the tool's result, so it does not
    # tell the user the action is done.
    def result
      ToolResult.new(tool_call_id:, content: "Proposal #{id} created: #{tool} #{JSON.generate(input)}. " \
        "Nothing has changed yet: the user must confirm it in the app before it happens. Tell the user what it will do.")
    end
  end
end
