require "json"

module TinyAgent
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
  # Long texts are cut to MAX_TEXT characters; the trace keeps them whole.
  class Story
    MAX_TEXT = 200

    def initialize(trace)
      @trace = trace
    end

    def to_s
      lines = [question, outcome, totals]
      lines << ""
      lines.concat(trace.steps.each_with_index.map { |step, index| "#{index + 1}. #{step_line(step)}" })
      lines.join("\n")
    end

    private

    attr_reader :trace

    def question
      earlier = trace.history_size
      note = earlier.zero? ? "" : " (after #{plural(earlier, "earlier message")})"
      "Question: #{quote(trace.question)}#{note}"
    end

    def outcome
      case trace.status
      when :ok then "Answer: #{quote(last_text)}"
      when :truncated then "Cut off at the token limit. Partial answer: #{quote(last_text)}"
      when :refused then "The model refused to answer."
      when :turn_limit then "Stopped after #{plural(trace.model_calls.size, "model call")}: the model still wanted tools."
      when :unexpected_stop then "Stopped: the model stopped for a reason the gem does not know."
      when :error then "Failed: #{trace.error}"
      else "Still running."
      end
    end

    def totals
      parts = []
      parts << "Took #{seconds(trace.duration)}" if trace.duration
      parts << plural(trace.model_calls.size, "model call")
      parts << plural(trace.tool_runs.size, "tool run")
      usage = trace.usage
      parts << "#{number(usage.total)} tokens (#{number(usage.input_tokens)} in, #{number(usage.output_tokens)} out)"
      parts << format("cost $%.4f", trace.cost) if trace.cost
      "#{parts.join(", ")}."
    end

    def step_line(step)
      case step
      in Trace::ModelCall then model_call_line(step)
      in Trace::ToolRun then tool_run_line(step)
      end
    end

    def model_call_line(call)
      asked = call.equal?(trace.model_calls.first) ? "Asked the model" : "Asked the model again, with the tool results"
      "#{asked} (#{seconds(call.duration)}, #{number(call.usage.total)} tokens). #{what_the_model_did(call)}"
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

    def tool_run_line(run)
      ran = "Ran #{run.name} #{JSON.generate(run.input)} (#{seconds(run.duration)})"
      run.error ? "#{ran}. It failed: #{cut(run.content)}" : "#{ran}: #{cut(run.content)}"
    end

    def last_text
      trace.model_calls.last&.text.to_s
    end

    def quote(text)
      %("#{cut(text)}")
    end

    def cut(text)
      (text.length > MAX_TEXT) ? "#{text[0, MAX_TEXT]}..." : text
    end

    def seconds(value)
      (value < 1) ? "#{(value * 1000).round} ms" : format("%.1f s", value)
    end

    def number(value)
      value.to_s.reverse.scan(/\d{1,3}/).join(",").reverse
    end

    def plural(count, word)
      "#{count} #{word}#{"s" unless count == 1}"
    end
  end
end
