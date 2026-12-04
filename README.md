# tiny_agent

A small LLM agent loop in plain Ruby, written to be read.

The whole library is under 500 lines. It is meant for learning how an agent
works inside: how the loop decides to keep going, how tool calls travel
between the model and your code, and where a provider such as Anthropic
plugs in. Read it in an afternoon, run the tests, change things.

> **Not for production.** If you need a maintained, multi-provider LLM
> library for Ruby or Rails, use [RubyLLM](https://rubyllm.com). tiny_agent
> follows a similar design on purpose, so what you learn here carries over.

## The idea in one paragraph

You ask a question. The agent sends it to the model along with the
definitions of your tools. If the model answers with text, you are done. If
it asks to run tools instead, the agent runs them, sends the results back,
and asks again. It repeats until the model stops asking for tools, or until
a call limit is reached as a safety net.

## Reading order

Read the files in this order; each builds on the previous ones.

| File | What it teaches |
|---|---|
| `lib/tiny_agent/response.rb` | The gem's own vocabulary: `Response`, `ToolCall`, `ToolResult`. Nothing else in the loop knows a provider's format. |
| `lib/tiny_agent/tool.rb` | An abstract base class. A tool defines `name`, `description`, `input_schema` and `call(input)`; the base turns failures into error results. |
| `lib/tiny_agent/missing_tool.rb` | The Null Object pattern: what the toolbox returns for a tool name the model made up. |
| `lib/tiny_agent/toolbox.rb` | Finding a tool by name, and discovering every tool in a module by reflection. |
| `lib/tiny_agent/agent/run.rb` | **The loop.** One run per question: call the model, run tools, record history, repeat. |
| `lib/tiny_agent/result.rb` | Why the loop stopped, as a status the caller can act on. |
| `lib/tiny_agent/agent.rb` | The configuration: adapter, tools, limits. Starts a run per question. |
| `lib/tiny_agent/agent/conversation.rb` | A chat session: several questions that share one history. |
| `lib/tiny_agent/providers/anthropic.rb` | An adapter: translates the gem's messages to the Anthropic Messages API and back. |
| `lib/tiny_agent/providers.rb` | A factory that picks an adapter by name, and loads its SDK only when used. |
| `lib/tiny_agent/configuration.rb`, `railtie.rb` | Wiring for apps, including Rails. |

## How the loop works

```
ask(question)
  └─ Run.new(question)                      history = [user question]
       ├─ llm.chat(messages, tools) ──────▶ Response
       │
       ├─ response.stop == :tool_use ?
       │     no  ─▶ Result.from(response)   :ok, :truncated, :refused, :unexpected_stop
       │     yes ─▶ calls >= max_calls ?
       │              yes ─▶ Result :turn_limit
       │              no  ─▶ run each ToolCall ─▶ ToolResult
       │                     record assistant + tool messages
       │                     └─ back to llm.chat
```

The loop itself is a dozen lines in `Agent::Run#call`:

```ruby
def call
  response = send_message
  while expecting_tool?(response)
    return Result.new(status: :turn_limit, text: "") if turns >= max_calls
    add_tool_turn(response, run_tools(response))
    response = send_message
  end
  Result.from(response)
end
```

### What happens when things go wrong

| Situation | Who handles it | Outcome |
|---|---|---|
| A tool raises an exception | `Tool#result_for` | An error `ToolResult` goes to the model; the loop continues. |
| The model calls a tool that does not exist | `Toolbox#find` returns a `MissingTool` | Same: an error result, the loop continues. |
| A tool subclass forgot to define `call` | Nobody, on purpose | `NotImplementedError` is not a `StandardError`, so it is not rescued and fails loudly. |
| The reply was cut off by the token limit | `Result.from` | `:truncated`, with the partial text. No tools run. |
| The model refused | `Result.from` | `:refused`. |
| The model keeps asking for tools | `Agent::Run` | `:turn_limit` after `max_calls` calls (6 by default). |

## Design decisions worth discussing

These are the questions this code was shaped by. Each one has a commit in
the history that shows the change.

- **One responsibility per class.** `Agent` is configuration, `Run` is one
  execution, `Toolbox` finds tools, `Tool` runs itself and reports its own
  failure, `Result` interprets why the model stopped.
- **Its own message format.** The loop never sees `stop_reason` or
  `tool_use` blocks. An adapter translates both ways, so a second provider
  is a new adapter and nothing else.
- **Optional provider dependency.** The gemspec depends on nothing. The
  Anthropic adapter calls `require "anthropic"` only when it is built, and
  says which gem to add if it is missing. Rails' ActiveStorage does the same
  with cloud SDKs.
- **Inheritance for tools, reflection for discovery.** Tools subclass an
  abstract `Tool`; `Toolbox.from_namespace(Tools)` offers every subclass in
  a module, so adding a tool is adding a file. The trade-off: every class in
  that module reaches the model, and each must be built with no arguments.
- **Convention over configuration.** The tools live in a top-level `Tools`
  module, so there is nothing to configure: `TinyAgent.agent` looks for it
  on every question. Without one, the agent offers no tools.
- **Fail at boot, not on the first question.** The API key is passed
  explicitly or read from `ANTHROPIC_API_KEY`. Without one, building the
  adapter raises `TinyAgent::Providers::MissingApiKey`, and that happens in
  `TinyAgent.configure`, when the app starts.
- **A new `Run` per question, a stateless `Agent`.** State of one question
  (history, call count) lives in the run. The agent only holds the
  configuration and builds runs with it, so it can serve many questions,
  even at the same time.
- **A conversation only carries history.** `Agent::Conversation` hands each
  `Run` the earlier messages and keeps the new ones. It keeps them only when
  the question ends `:ok`, so the history never ends with tool calls that
  have no results, which the API would reject.
- **Testable without the network.** `FakeLLM` is a scripted adapter; every
  test of the loop runs against it.

## Using it

### Plain Ruby

```ruby
require "tiny_agent"

module Tools
  class GetBalance < TinyAgent::Tool
    def name = "get_balance"
    def description = "Total of the user's expenses."
    def input_schema = {type: "object", properties: {}}
    def call(_input) = 1032.40
  end
end

# The app brings the provider gem: add gem "anthropic" to your Gemfile.
TinyAgent.configure(
  provider: "anthropic",
  api_key: ENV["ANTHROPIC_API_KEY"],
  model: "claude-sonnet-5-5",
  max_tokens: 16_000,
  max_calls: 6
)

result = TinyAgent.agent.ask("How much have I spent?")
result.status # => :ok
result.text   # => "You have spent 1032.40 in total."
```

Every `TinyAgent::Tool` subclass in the top-level `Tools` module is
offered to the model, sorted by class name. `TinyAgent.agent` returns a new
agent each time, sharing the adapter built by `configure`; it is built
again so that, in development, a reloaded tool is picked up.

The agent keeps no state of a question. To see what happened in one, build
the `Run` yourself and read it after calling it:

```ruby
run = TinyAgent.agent.run("How much have I spent?")
run.call     # => the Result
run.messages # => the question, tool turns and answer
run.turns    # => the number of model calls
```

#### Conversations

`agent.ask` starts from nothing, so each question is on its own. For a chat,
where a question builds on the previous ones, start a conversation:

```ruby
chat = TinyAgent.conversation
chat.ask("How much did I spend on rent?").text # => "900.00"
chat.ask("And on groceries?").text             # => "132.40"
chat.messages # the questions, tool turns and answers so far
```

How the pieces compare to a chat app:

| In a chat app | In tiny_agent |
|---|---|
| The app and its connection, set up once | The adapter built by `TinyAgent.configure` |
| A session | `TinyAgent.conversation` (an `Agent::Conversation`) |
| One message and its answer | `conversation.ask`, which runs one `Agent::Run` |
| The model calling tools until it answers | The loop in `Run#call` |

A question that does not end `:ok` (truncated, refused, turn limit) is left
out of the history: the next question goes on from the last good answer.

#### The API key

`api_key:` is optional; without it the adapter reads `ANTHROPIC_API_KEY`.
If neither has a value (an empty string counts as none), `configure` raises:

```
TinyAgent::Providers::MissingApiKey: ANTHROPIC_API_KEY is not set: export it
or pass api_key: to the anthropic provider
```

Passing `api_key: ENV["ANTHROPIC_API_KEY"]` anyway makes it visible in the
code where the key comes from.

### Rails

Add both gems:

```ruby
gem "tiny_agent"
gem "anthropic"
```

Create `config/tiny_agent.yml`. A Railtie reads it at boot, so no
initializer is needed:

```yaml
shared:
  provider: anthropic
  api_key: <%= ENV["ANTHROPIC_API_KEY"] %>
  model: claude-sonnet-5-5
  max_tokens: 16000
  max_calls: 6

test:
  api_key: not-used-in-tests
```

Every key is passed to `TinyAgent.configure`, so the file holds only
settings: `provider`, `api_key`, `model`, `max_tokens`, `max_calls`. Rails'
`config_for` merges `shared` into the current environment. The test
environment gets a dummy key, because the app stops at boot without one and
tests should never reach the real API. To read the key from credentials
instead, use `<%= Rails.application.credentials.dig(:anthropic, :api_key) %>`.

What the Railtie does, in `config.to_prepare` (at boot, and again after
each code reload in development):

1. Returns if `config/tiny_agent.yml` does not exist.
2. Calls `TinyAgent.configure(**Rails.application.config_for(:tiny_agent))`.
3. Eager loads the `Tools` namespace. Zeitwerk loads classes only when they
   are first used, and reflection can only find classes that are loaded.

Then, anywhere in the app:

```ruby
result = TinyAgent.agent.ask(params.require(:question))
render json: {status: result.status, text: result.text}
```

#### Generating a tool

The tools belong to the app: each is a file in `app/models/tools/`, in the
`Tools` module. Generate one; anything not given as an option is asked in
the terminal:

```
bin/rails generate tiny_agent:tool get_category_total \
  --description "Total spent in one category." \
  --params "category_id:integer:required:Id from find_category" month:string
```

Each parameter is `name:type[:required][:description]`, with type one of
`string`, `integer`, `number` or `boolean`. A description may contain
colons; it is everything after the third one. Asked interactively, the
generator prompts for the tool's description, then for each parameter its
name, type, an optional description and whether it is required.

This writes `app/models/tools/get_category_total.rb` and its test. The
generated `call` raises a plain error until you write it, so a model that
calls it early gets an error result instead of crashing the question.

### A whole Rails app in one file

[`examples/rails_app.rb`](examples/rails_app.rb) is a complete Rails app in
about 100 lines: a `Tools` module with two tools, an `App` with one route,
a controller that calls `TinyAgent.agent.ask`, and the configuration. It
installs its own gems with `bundler/inline`.

```
export ANTHROPIC_API_KEY=...
ruby examples/rails_app.rb
curl -X POST localhost:3000/ask -d "question=How much did I spend on rent?"
# => {"status":"ok","text":"..."}
```

It calls the real API, so it costs tokens. With no `config/` folder the
Railtie does nothing, and the file calls `TinyAgent.configure` itself, after
`App.initialize!`; that call stops the app if the key is missing. Requiring
the file from another script loads the app without starting the server,
which is how to test it with a fake adapter:

```ruby
require_relative "examples/rails_app" # still needs a key, even a dummy one
TinyAgent.configure(llm: my_fake_llm)
Rack::MockRequest.new(App).post("/ask", params: {question: "Rent?"})
```

## Running the tests

```
bundle install
bundle exec rake test
```

`rake test` runs two suites in separate processes: `test:lib` for the gem,
and `test:rails` for the generator and the Railtie. They are kept apart
because loading Rails adds methods to core classes, which could hide a bug
in the gem. No test calls a real API.

## Exercises

Ways to learn more by changing the code:

1. Write an OpenAI adapter in `lib/tiny_agent/providers/`. Only the adapter
   and the factory should change.
2. Add a `max_cost` limit next to `max_calls`.
3. Ask for confirmation before running a tool marked as dangerous.
4. Stream the answer: what would `Run` and the adapter need to share?
5. Save each `Run` for auditing. What would you store, and where?
6. Keep a conversation across HTTP requests in Rails. `messages` holds
   `ToolCall` and `ToolResult` objects: how would you store and rebuild them?

## Requirements

Ruby 3.2 or newer. The Anthropic provider is tested with the `anthropic`
gem 2.17, and the generator and the Railtie with Rails 8.1.
