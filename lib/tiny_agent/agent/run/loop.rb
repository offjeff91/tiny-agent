module TinyAgent
  class Agent
    class Run
      # Ask the model, run the tools it asks for, repeat until it answers.
      # The limits, included after it, wrap its hooks: ask_model, chat,
      # chat_options, run_tools and run_tool.
      module Loop
        def call
          catch(:stop) do
            response = ask_model
            while expecting_tool?(response)
              add_tool_turn(response, run_tools(response))
              response = ask_model
            end
            conclude(response)
          end
        end

        private

        def ask_model = send_message

        def send_message
          @turns += 1
          chat
        end

        def chat = llm.chat(messages:, tools: toolbox.definitions, **chat_options)

        def chat_options = {}

        def run_tools(response) = response.tool_calls.map { |call| run_tool(call) }

        def run_tool(call) = toolbox.find(call.name).result_for(call)

        def stop(status) = throw(:stop, Result.new(status:, text: ""))

        def conclude(response)
          add_answer(response) if response.stop == :done
          Result.from(response)
        end

        def expecting_tool?(response) = response.stop == :tool_use

        def add_tool_turn(response, tool_results)
          messages << {role: :assistant, text: response.text, tool_calls: response.tool_calls}
          messages << {role: :tool, results: tool_results}
        end

        def add_answer(response)
          messages << {role: :assistant, text: response.text, tool_calls: []}
        end
      end
    end
  end
end
