require "json"

# Everything tiny_agent tells, in one place. The classes have no telling in
# them: this script tells storytelling which method of Agent::Run is the
# story, which are its steps, and what each value reads like.
#
#   Question: "How much did I spend on rent?"
#   Answer: "You spent 900.00 on rent."
#   Took 3.5 s, 2 model calls, 1 tool run, 1,100 tokens (1,000 in, 100 out), cost $0.0045.
#
#   1. Asked the model (1.5 s, 840 tokens). It asked to run get_category_total {"category_id":3}.
#   2. Ran get_category_total {"category_id":3} (10 ms): 900.0
#   3. Asked the model again, with the tool results (2.0 s, 260 tokens). It answered: "You spent 900.00 on rent."
Storytelling.tell TinyAgent::Agent::Run do
  story :call, as: TinyAgent::Trace, reader: :trace, clock: :clock,
    with: -> { {question: @question, history_size: @history_size, pricing: @pricing} }

  step :send_message do |response, took|
    "#{asked} (#{took}, #{number(response.usage.total)} tokens). #{what_the_model_did(response)}"
  end

  step :run_tool do |result, took, call|
    ran = "Ran #{call.name} #{JSON.generate(call.input)} (#{took})"
    result.error ? "#{ran}. It failed: #{cut(result.content)}" : "#{ran}: #{cut(result.content)}"
  end

  outcome by: :status,
    ok: ->(_) { "Answer: #{quote(last_text)}" },
    truncated: ->(_) { "Cut off at the token limit. Partial answer: #{quote(last_text)}" },
    refused: "The model refused to answer.",
    turn_limit: ->(_) { "Stopped after #{plural(calls(:send_message).size, "model call")}: the model still wanted tools." },
    unexpected_stop: "Stopped: the model stopped for a reason the gem does not know.",
    error: ->(message) { "Failed: #{message}" },
    running: "Still running."

  total :usage, from: :send_message, by: ->(response) { response.usage }, start: TinyAgent::Usage.none

  header { "Question: #{quote(chronicle.question)}#{history_note}" }
  header { outcome }
  header { totals }

  helpers do
    def history_note
      earlier = chronicle.history_size
      earlier.zero? ? "" : " (after #{plural(earlier, "earlier message")})"
    end

    def totals
      usage = chronicle.usage
      parts = []
      parts << "Took #{seconds(chronicle.duration)}" if chronicle.duration
      parts << plural(calls(:send_message).size, "model call")
      parts << plural(calls(:run_tool).size, "tool run")
      parts << "#{number(usage.total)} tokens (#{number(usage.input_tokens)} in, #{number(usage.output_tokens)} out)"
      parts << format("cost $%.4f", chronicle.cost) if chronicle.cost
      "#{parts.join(", ")}."
    end

    def asked
      step.equal?(calls(:send_message).first) ? "Asked the model" : "Asked the model again, with the tool results"
    end

    def what_the_model_did(response)
      case response.stop
      when :tool_use
        tools = response.tool_calls.map { |call| "#{call.name} #{JSON.generate(call.input)}" }.join(", ")
        said = response.text.empty? ? "It" : "It said #{quote(response.text)} and"
        "#{said} asked to run #{tools}."
      when :done then "It answered: #{quote(response.text)}"
      when :truncated then "It ran out of tokens: #{quote(response.text)}"
      when :refused then "It refused."
      else "It stopped for a reason the gem does not know."
      end
    end

    def last_text = calls(:send_message).last&.value&.text.to_s
  end
end
