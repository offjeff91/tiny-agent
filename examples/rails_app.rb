# A whole Rails app in one file that answers questions with tiny_agent.
#
#   ANTHROPIC_API_KEY=... ruby examples/rails_app.rb
#   curl -X POST localhost:3000/ask -d "question=How much did I spend on rent?"
#
# It talks to the real API, so it needs a key: without ANTHROPIC_API_KEY
# the app stops at boot with TinyAgent::Providers::MissingApiKey. Requiring
# this file from another script loads the app without starting the server.
require "bundler/inline"

gemfile do
  source "https://rubygems.org"

  gem "railties", "~> 8.1"
  gem "puma"
  gem "rackup"
  gem "anthropic", "~> 2.17"
  gem "tiny_agent", path: File.expand_path("..", __dir__)
end

require "action_controller/railtie"
require "tiny_agent"

# The tools: by convention, every TinyAgent::Tool subclass in a top-level
# Tools module is offered to the model. In a regular app each one would be
# a file in app/models/tools/.
module Tools
  class FindCategory < TinyAgent::Tool
    IDS = {"groceries" => 7, "rent" => 3}

    def name
      "find_category"
    end

    def description
      "Find the id of an expense category by its name."
    end

    def input_schema
      {type: "object", properties: {name: {type: "string", description: "Category name, like rent"}}, required: ["name"]}
    end

    def call(input)
      IDS.fetch(input[:name].downcase, "not found")
    end
  end

  class GetCategoryTotal < TinyAgent::Tool
    TOTALS = {7 => 132.40, 3 => 900.00}

    def name
      "get_category_total"
    end

    def description
      "Total spent in one category, given the category id."
    end

    def input_schema
      {type: "object", properties: {category_id: {type: "integer"}}, required: ["category_id"]}
    end

    def call(input)
      TOTALS.fetch(input[:category_id], "not found")
    end
  end
end

class App < Rails::Application
  config.root = __dir__
  config.eager_load = false
  config.logger = Logger.new($stdout)
  config.secret_key_base = "only-for-this-example" # skips writing tmp/local_secret.txt
  config.hosts.clear

  routes.append do
    post "/ask" => "questions#create"
  end
end

class QuestionsController < ActionController::API
  def create
    result = TinyAgent.agent.ask(params.require(:question))
    render json: {status: result.status, text: result.text}
  end
end

App.initialize!

# What a regular app keeps in config/tiny_agent.yml. With no config/ folder
# here, the gem's Railtie does nothing and the app configures it directly.
TinyAgent.configure(
  provider: "anthropic",
  api_key: ENV["ANTHROPIC_API_KEY"],
  model: "claude-sonnet-5-5",
  max_tokens: 16_000,
  max_calls: 6
)

if __FILE__ == $PROGRAM_NAME
  require "rackup"
  Rackup::Server.start(app: App, Port: 3000)
end
