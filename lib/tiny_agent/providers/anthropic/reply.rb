module TinyAgent
  module Providers
    class Anthropic
      # A Messages API reply, as the gem's Response.
      module Reply
        STOPS = {end_turn: :done, tool_use: :tool_use, max_tokens: :truncated, refusal: :refused}

        module_function

        def response(reply)
          Response.new(
            stop: STOPS.fetch(reply.stop_reason, :other),
            text: reply.content.select { |block| block.type == :text }.map(&:text).join,
            tool_calls: reply.content.select { |block| block.type == :tool_use }.map { |block| tool_call(block) },
            usage: usage(reply.usage)
          )
        end

        def usage(usage)
          return Usage.none if usage.nil?
          Usage.new(input_tokens: usage.input_tokens, output_tokens: usage.output_tokens)
        end

        def tool_call(block)
          ToolCall.new(id: block.id, name: block.name, input: block.input)
        end
      end
    end
  end
end
