# A budget assistant in the terminal, to watch the agent loop run.
#
#   ruby examples/client.rb          four questions, one after the other
#   ruby examples/client.rb --chat   type your own questions; an empty line ends
#
# The model is a fake one, written below: it picks tools by looking for words
# in the question, and waits a little to feel like a real model. No API key,
# no network, no cost. As each question runs, the lines that start with an
# arrow show the loop live; after it, the story tells it again with times,
# tokens and cost. At the end, a summary of every question.
#
#   ANTHROPIC_API_KEY=... ruby examples/client.rb --real
#
# asks the real Claude instead, with the same tools. That one costs tokens.
# Run it from the repository: bundler/setup finds tiny_agent and storytelling
# through the Gemfile.
require "bundler/setup"
require "tiny_agent"
require "tiny_agent/storytelling" # TinyAgent.narrate, stories, costs and saved questions
require "tmpdir"

# The user's data, and the tools that read it.
CATEGORIES = {"rent" => 3, "groceries" => 7, "transport" => 9}
TOTALS = {3 => 900.0, 7 => 132.4, 9 => 58.5}
BALANCE = 1032.40

module Tools
  class GetBalance < TinyAgent::Tool
    def read_only? = true

    def name = "get_balance"

    def description = "The user's current balance."

    def input_schema = {type: "object", properties: {}}

    def call(_input) = BALANCE
  end

  class FindCategory < TinyAgent::Tool
    def read_only? = true

    def name = "find_category"

    def description = "The id of a spending category, from its name, like rent."

    def input_schema = {type: "object", properties: {name: {type: "string"}}, required: ["name"]}

    def call(input) = CATEGORIES.fetch(input[:name]) { raise "no category named #{input[:name]}" }
  end

  class GetCategoryTotal < TinyAgent::Tool
    def read_only? = true

    def name = "get_category_total"

    def description = "Total spent this month in one category, by its id from find_category."

    def input_schema = {type: "object", properties: {category_id: {type: "integer"}}, required: ["category_id"]}

    def call(input) = TOTALS.fetch(input[:category_id])
  end
end

# A pretend model. A real one reads the question and the tool definitions;
# this one only looks for words it knows. Like a real one, it answers
# chat(messages:, tools:, timeout:) with a Response, so the agent cannot tell.
class PretendModel
  # pets is a word the model knows but the data has not: its tool fails.
  WORDS = %w[rent groceries transport pets]

  def chat(messages:, tools:, timeout: nil)
    sleep(rand(0.4..1.0))
    last = messages.last
    response = last.is_a?(TinyAgent::Message::Tool) ? after_tools(messages, last.results.last) : first_reply(last.text.downcase)
    with_usage(response, messages)
  end

  private

  def first_reply(question)
    word = WORDS.find { |w| question.include?(w) }
    if question.include?("balance") then wants("get_balance", {})
    elsif word then wants("find_category", {name: word})
    else answer("I can tell you your balance, or what you spent on rent, groceries or transport.")
    end
  end

  # What to do with the result of the tool it asked for last.
  def after_tools(messages, result)
    asked = messages.grep(TinyAgent::Message::Assistant).flat_map(&:tool_calls)
    return answer("Sorry, I could not look that up (#{result.content}).") if result.error

    case asked.last.name
    when "get_balance" then answer("Your balance is #{money(result.content)}.")
    when "find_category" then wants("get_category_total", {category_id: result.content.to_i})
    when "get_category_total"
      category = asked.reverse.find { |call| call.name == "find_category" }.input[:name]
      answer("You spent #{money(result.content)} on #{category} this month.")
    end
  end

  def wants(name, input)
    TinyAgent::Response.new(stop: :tool_use, tool_calls: [TinyAgent::ToolCall.new(id: "toolu_#{rand(10**6)}", name:, input:)])
  end

  def answer(text) = TinyAgent::Response.new(stop: :done, text:)

  # About four characters a token, plus the tool definitions sent each time.
  def with_usage(response, messages)
    input = messages.sum { |message| message.to_s.length } / 4 + 300
    output = response.text.length / 4 + response.tool_calls.size * 20 + 5
    response.with(usage: TinyAgent::Usage.new(input_tokens: input, output_tokens: output))
  end

  def money(content) = format("%.2f", content.to_f).sub(/(\d)(\d{3})\./, '\1,\2.')
end

# Wraps any adapter and prints each model call as it happens. It is an
# adapter itself, chat(messages:, tools:, timeout:), so the agent uses it unchanged.
class Narrated
  def initialize(llm)
    @llm = llm
  end

  def chat(messages:, tools:, timeout: nil)
    show_tool_results(messages.last.results) if messages.last.is_a?(TinyAgent::Message::Tool)
    say "→ asking the model (#{messages.size} #{(messages.size == 1) ? "message" : "messages"}, #{tools.size} tools)..."
    response = @llm.chat(messages:, tools:, timeout:)
    response.tool_calls.each { |call| say "← it wants to run #{call.name} #{JSON.generate(call.input)}" }
    say "← it answered" if response.stop == :done
    response
  end

  private

  def show_tool_results(results)
    results.each { |result| say "✓ tool #{result.error ? "failed" : "returned"}: #{result.content}" }
  end

  def say(text) = puts(Color.dim("   #{text}"))
end

module Color
  def self.paint(code, text) = $stdout.tty? ? "\e[#{code}m#{text}\e[0m" : text

  def self.dim(text) = paint(2, text)

  def self.bold(text) = paint(1, text)

  def self.green(text) = paint(32, text)
end

real = ARGV.include?("--real")
model = real ? TinyAgent::Providers.build("anthropic", model: "claude-sonnet-5-5") : PretendModel.new
saved = File.join(Dir.tmpdir, "tiny_agent_client.jsonl")

# Example prices, in dollars per million tokens; check your provider's.
TinyAgent.configure(llm: Narrated.new(model), pricing: {input_tokens: 3.0, output_tokens: 15.0})
Storytelling.configure TinyAgent, file: saved, keep_for: 7

# keep: true makes it a conversation: each question goes with the earlier ones.
chat = TinyAgent.agent(keep: true)

# narrate hears every question asked inside its block, without the code in
# the block knowing; its value is what the block returned.
ask = lambda do |question|
  puts Color.bold("\nYou: #{question}")
  narration = TinyAgent.narrate { chat.ask(question) }
  result = narration.value
  puts Color.green("Agent (#{result.status}): #{result.text}")
  puts Color.dim("\n   The story of this question:")
  puts narration.stories.first.gsub(/^(?=.)/, "   ")
end

# The whole session in one more narrate: blocks may nest, each hears its own.
session = TinyAgent.narrate do
  if ARGV.include?("--chat")
    puts "Ask about your balance or spending (rent, groceries, transport). An empty line ends."
    loop do
      print "\n> "
      question = $stdin.gets.to_s.strip
      break if question.empty?
      ask.call(question)
    end
  else
    ["What is my balance?", "How much did I spend on rent?", "And on groceries?", "What about pets?"].each do |question|
      ask.call(question)
      sleep 1
    end
  end
end

puts Color.bold("\n#{session.to_s.lines.last}")
puts Color.dim("Every question is also saved, for 7 days, in #{saved} " \
  "(#{Storytelling::Recorders::JsonLines.new(saved).records.size} there now).")
