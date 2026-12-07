module TinyAgent
  module Providers
    class Anthropic
      # The gem's messages and tool definitions, as the Messages API takes them.
      module Request
        module_function

        def build(model:, max_tokens:, messages:, tools:, timeout:)
          request = {model:, max_tokens:, tools: tools.map { |tool| tool(tool) }, messages: messages.map { |message| message(message) }}
          request[:request_options] = {timeout:, max_retries: 0} if timeout
          request
        end

        # The gem's tool definition happens to match the API's; say so here,
        # where a different provider would translate it.
        def tool(tool) = {name: tool[:name], description: tool[:description], input_schema: tool[:input_schema]}

        def message(message)
          case message
          in Message::User(text:)
            {role: "user", content: text}
          in Message::Assistant(text:, tool_calls:)
            {role: "assistant", content: text_blocks(text) + tool_calls.map { |call| tool_use_block(call) }}
          in Message::Tool(results:)
            {role: "user", content: results.map { |result| tool_result_block(result) }}
          end
        end

        def text_blocks(text)
          text.empty? ? [] : [{type: "text", text:}]
        end

        def tool_use_block(call)
          {type: "tool_use", id: call.id, name: call.name, input: call.input}
        end

        def tool_result_block(result)
          block = {type: "tool_result", tool_use_id: result.tool_call_id, content: result.content}
          result.error ? block.merge(is_error: true) : block
        end
      end
    end
  end
end
