# The smallest Rails app that answers questions with tiny_agent.
#
#   ANTHROPIC_API_KEY=... ruby examples/rails_app.rb
#   curl localhost:3000/ask -d "question=What is my balance?"
require "bundler/inline"

gemfile do
  source "https://rubygems.org"
  gem "railties", "~> 8.1"
  gem "puma"
  gem "rackup"
  gem "anthropic", "~> 2.17"
  gem "storytelling", path: File.expand_path("../../storytelling", __dir__)
  gem "tiny_agent", path: File.expand_path("..", __dir__)
end

require "action_controller/railtie"

# Every TinyAgent::Tool in the Tools module is offered to the model.
module Tools
  class GetBalance < TinyAgent::Tool
    def read_only? = true

    def name = "get_balance"

    def description = "The user's current balance."

    def input_schema = {type: "object", properties: {}}

    def call(_input) = 1032.40
  end
end

class App < Rails::Application
  config.root = __dir__
  config.eager_load = false
  config.logger = Logger.new($stdout)
  config.secret_key_base = "example"
  routes.append { post "/ask" => "questions#create" }
end

class QuestionsController < ActionController::API
  def create = render(json: TinyAgent.agent.ask(params.require(:question)).to_h)
end

App.initialize!

# max_tokens (16_000) and max_calls (6) keep their defaults. The script's
# log: true prints the story of each question: its steps, time and tokens.
TinyAgent.configure(provider: "anthropic", api_key: ENV["ANTHROPIC_API_KEY"], model: "claude-sonnet-5-5")
require "tiny_agent/storytelling"
Storytelling.configure(TinyAgent, log: true)

Rackup::Server.start(app: App, Port: 3000) if __FILE__ == $PROGRAM_NAME
