require "json"

module TinyAgent
  class Trace
    # Tells a Trace in plain English: the question, how it ended, the totals,
    # then one numbered line per model call and tool run.
    #
    #   Question: "How much did I spend on rent?"
    #   Answer: "You spent 900.00 on rent."
    #   Took 3.5 s, 2 model calls, 1 tool run, 1,100 tokens (1,000 in, 100 out), cost $0.0045.
    #
    #   1. Asked the model (1.5 s, 840 tokens). It asked to run get_category_total {"category_id":3}.
    #   2. Ran get_category_total {"category_id":3} (10 ms): 900.0
    #   3. Asked the model again, with the tool results (2.0 s, 260 tokens). It answered: "You spent 900.00 on rent."
    #
    # Storytelling::Story lays the lines out; this class only says what they
    # read. Long texts are cut to Format::MAX_TEXT characters; the trace keeps
    # them whole.
    class Story < Storytelling::Story
      header { "Question: #{quote(subject.question)}#{history_note}" }
      header { outcome }
      header { totals }

      step(ModelCall) do |call|
        "#{asked(call)} (#{seconds(call.duration)}, #{number(call.usage.total)} tokens). #{what_the_model_did(call)}"
      end

      step(ToolRun) do |run|
        ran = "Ran #{run.name} #{JSON.generate(run.input)} (#{seconds(run.duration)})"
        run.error ? "#{ran}. It failed: #{cut(run.content)}" : "#{ran}: #{cut(run.content)}"
      end

      private

      def history_note
        earlier = subject.history_size
        earlier.zero? ? "" : " (after #{plural(earlier, "earlier message")})"
      end

      def outcome
        case subject.status
        when :ok then "Answer: #{quote(last_text)}"
        when :truncated then "Cut off at the token limit. Partial answer: #{quote(last_text)}"
        when :refused then "The model refused to answer."
        when :turn_limit then "Stopped after #{plural(subject.model_calls.size, "model call")}: the model still wanted tools."
        when :unexpected_stop then "Stopped: the model stopped for a reason the gem does not know."
        when :error then "Failed: #{subject.error}"
        else "Still running."
        end
      end

      def totals
        parts = []
        parts << "Took #{seconds(subject.duration)}" if subject.duration
        parts << plural(subject.model_calls.size, "model call")
        parts << plural(subject.tool_runs.size, "tool run")
        usage = subject.usage
        parts << "#{number(usage.total)} tokens (#{number(usage.input_tokens)} in, #{number(usage.output_tokens)} out)"
        parts << format("cost $%.4f", subject.cost) if subject.cost
        "#{parts.join(", ")}."
      end

      def asked(call)
        call.equal?(subject.model_calls.first) ? "Asked the model" : "Asked the model again, with the tool results"
      end

      def what_the_model_did(call)
        case call.stop
        when :tool_use
          tools = call.tool_calls.map { |tool_call| "#{tool_call.name} #{JSON.generate(tool_call.input)}" }.join(", ")
          said = call.text.empty? ? "It" : "It said #{quote(call.text)} and"
          "#{said} asked to run #{tools}."
        when :done then "It answered: #{quote(call.text)}"
        when :truncated then "It ran out of tokens: #{quote(call.text)}"
        when :refused then "It refused."
        else "It stopped for a reason the gem does not know."
        end
      end

      def last_text
        subject.model_calls.last&.text.to_s
      end
    end
  end
end
