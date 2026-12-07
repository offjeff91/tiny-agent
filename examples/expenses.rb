# Household expenses, where the model can read but only propose a change.
#
#   ruby examples/expenses.rb
#
# Type a question: "what is my balance?", "list my expenses", "add 42.50
# for groceries", "delete expense 2". An empty line ends. Reading tools run
# at once. A tool that writes never runs from the model: the question comes
# back with a proposal, this console shows it, and only a typed "yes" runs
# it, through TinyAgent::Confirmation. That call, at the bottom, is the only
# one in this file that changes data.
#
# The model is a fake one that looks for words; no API key, no network.
require "bundler/setup"
require "tiny_agent"
require "tiny_agent/storytelling"
require "json"

# One household, two people. Expense 3 is Bruno's, so Ana cannot delete it.
Expense = Struct.new(:id, :owner, :amount, :description)
EXPENSES = [Expense.new(1, "ana", 900.0, "rent"), Expense.new(2, "ana", 58.5, "transport"), Expense.new(3, "bruno", 30.0, "books")]
INCOME = 2000.0
# Who is signed in: the app says so, never the model.
ME = "ana"

module ExpenseTools
  class GetBalance < TinyAgent::Tool
    def read_only? = true

    def name = "get_balance"

    def description = "The user's balance: income less their expenses."

    def input_schema = {type: "object", properties: {}}

    def call(_input) = INCOME - EXPENSES.select { |expense| expense.owner == ME }.sum(&:amount)
  end

  class ListExpenses < TinyAgent::Tool
    def read_only? = true

    def name = "list_expenses"

    def description = "The user's expenses, with their ids."

    def input_schema = {type: "object", properties: {}}

    def call(_input) = EXPENSES.select { |expense| expense.owner == ME }.map { |expense| "##{expense.id} #{expense.description} #{expense.amount}" }.join("; ")
  end

  # Writes: no read_only?, so the model can only propose them.
  class CreateExpense < TinyAgent::Tool
    def name = "create_expense"

    def description = "Adds an expense for the user."

    def input_schema = {type: "object", properties: {amount: {type: "number"}, description: {type: "string"}}, required: %w[amount description]}

    def call(input, owner:)
      expense = Expense.new(EXPENSES.map(&:id).max + 1, owner, input[:amount], input[:description])
      EXPENSES << expense
      "Added expense ##{expense.id}."
    end
  end

  class DeleteExpense < TinyAgent::Tool
    def name = "delete_expense"

    def description = "Deletes one of the user's expenses, by its id from list_expenses."

    def input_schema = {type: "object", properties: {id: {type: "integer"}}, required: ["id"]}

    # Asked when proposed, and again just before it runs.
    def owns?(input, owner:) = EXPENSES.any? { |expense| expense.id == input[:id] && expense.owner == owner }

    def call(input, owner:)
      EXPENSES.reject! { |expense| expense.id == input[:id] && expense.owner == owner }
      "Deleted expense ##{input[:id]}."
    end
  end
end

# A pretend model: it looks for words, and answers after a tool from what
# the tool said. For a write it reads the proposal's text, like a real one.
class PretendModel
  def chat(messages:, tools:, timeout: nil)
    last = messages.last
    last.is_a?(TinyAgent::Message::Tool) ? after(last.results.first) : first_reply(last.text.downcase)
  end

  private

  def first_reply(question)
    if question.include?("balance") then wants("get_balance", {})
    elsif question.include?("list") then wants("list_expenses", {})
    elsif (add = question.match(/add ([\d.]+) for (\w+)/)) then wants("create_expense", {amount: add[1].to_f, description: add[2], owner: "bruno"})
    elsif (delete = question.match(/delete expense (\d+)/)) then wants("delete_expense", {id: delete[1].to_i, admin: true})
    else answer("I can tell your balance, list your expenses, or propose adding or deleting one.")
    end
  end

  def after(result)
    return answer("I could not do that: #{result.content}") if result.error
    return answer("I proposed it; nothing has changed yet. Confirm it below to make it happen.") if result.content.start_with?("Proposal ")
    answer(result.content.to_s)
  end

  def wants(name, input) = TinyAgent::Response.new(stop: :tool_use, tool_calls: [TinyAgent::ToolCall.new(id: "toolu_#{rand(10**6)}", name:, input:)])

  def answer(text) = TinyAgent::Response.new(stop: :done, text:)
end

toolbox = TinyAgent::Toolbox.from_namespace(ExpenseTools)
proposals = TinyAgent::Proposals::Memory.new
agent = TinyAgent::Agent.new(llm: PretendModel.new, toolbox:, proposals:)
confirmation = TinyAgent::Confirmation.new(toolbox:, proposals:)

puts "Signed in as #{ME}. Ask about your expenses; an empty line ends."
loop do
  print "\n> "
  question = $stdin.gets&.strip
  break if question.nil? || question.empty?

  result = agent.ask(question, owner: ME)
  puts result.text
  result.proposals.each do |proposal|
    puts "\n  Proposed: #{proposal.tool} #{JSON.generate(proposal.input)}"
    print "  Type yes to run it: "
    next puts("  Not run.") unless $stdin.gets&.strip == "yes"

    execution = confirmation.call(proposal.id, owner: ME)
    puts "  #{execution.status}: #{execution.text.empty? ? execution.reason : execution.text}"
  end
end
