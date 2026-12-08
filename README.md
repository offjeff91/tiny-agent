# tiny_agent

A small LLM agent loop in plain Ruby, written to be read.

The library is about 1,050 lines of Ruby: some 920 for the agent, 105 for
the Rails tool generator, and 24 for telling what each question did. Of those,
a 14-line script, `lib/tiny_agent/storytelling/run.rb`, with 46 lines of YAML
in `run.en.yml` beside it, tells everything about each question. The telling
is built on [storytelling](https://github.com/offjeff91/storytelling), a gem
of about 1,600 lines written next to it. Lines are counted with `wc -l` over
the `.rb` files under each gem's `lib/`, blank lines and comments included. Most of both was written with an AI coding
agent: see [How it was built](#how-it-was-built). It is meant for
learning how an agent works inside: how the loop decides to keep going, how
tool calls travel between the model and your code, and where a provider
such as Anthropic plugs in. Read it in an afternoon, run the tests, change things.

> **Not for production.** If you need a maintained, multi-provider LLM
> library for Ruby or Rails, use [RubyLLM](https://rubyllm.com). tiny_agent
> follows a similar design on purpose, so what you learn here carries over.

**Contents:**
[The idea](#the-idea-in-one-paragraph) ·
[Quick start](#quick-start) ·
[Configuration](#configuration) ·
[Writing tools](#writing-tools) ·
[Asking questions](#asking-questions) ·
[Seeing what happened](#seeing-what-happened) ·
[Rails](#rails) ·
[The tool generator](#the-tool-generator) ·
[A Rails app in one file](#a-rails-app-in-one-file) ·
[Watching it run](#watching-it-run) ·
[API reference](#api-reference) ·
[How it works](#how-it-works) ·
[How it was built](#how-it-was-built) ·
[Running the tests](#running-the-tests) ·
[Exercises](#exercises)

## The idea in one paragraph

You ask a question. The agent sends it to the model along with the
definitions of your tools. If the model answers with text, you are done. If
it asks to run tools instead, the agent runs them, sends the results back,
and asks again. It repeats until the model stops asking for tools, or until
a call limit is reached as a safety net.

## Quick start

```ruby
# Gemfile: gem "tiny_agent", gem "storytelling" and gem "anthropic"
require "tiny_agent"

module Tools
  class GetBalance < TinyAgent::Tool
    def read_only? = true
    def name = "get_balance"
    def description = "The user's current balance."
    def input_schema = {type: "object", properties: {}}
    def call(_input) = 1032.40
  end
end

TinyAgent.configure(provider: "anthropic", api_key: ENV["ANTHROPIC_API_KEY"], model: "claude-sonnet-5-5")

result = TinyAgent.agent.ask("What is my balance?")
result.status # => :ok
result.text   # => "Your balance is 1,032.40."
```

## Configuration

`TinyAgent.configure` is called once, when the app starts. In Rails the gem
calls it for you from `config/tiny_agent.yml` (see [Rails](#rails)).

```ruby
TinyAgent.configure(
  provider: "anthropic",              # required, unless llm: is given
  api_key: ENV["ANTHROPIC_API_KEY"],  # default: ENV["ANTHROPIC_API_KEY"]
  model: "claude-sonnet-5-5",         # required, no default
  max_tokens: 16_000,                 # default: 16_000
  max_calls: 6,                       # default: 6
  deadline: 75,                       # default: 75 seconds per question
  max_result_bytes: 12_000,           # default: 12_000 bytes per tool result
  pricing: {input_tokens: 3.0, output_tokens: 15.0} # default: none, no costs
)
```

Telling what each question did is separate, and optional: it lives in
`lib/tiny_agent/storytelling/`, the only files that use the storytelling
gem, and loads only when you require it:

```ruby
require "tiny_agent/storytelling"

Storytelling.configure(TinyAgent,
  log: true,                          # default: false
  logger: Logger.new($stdout),        # default: $stdout; Rails.logger in Rails
  file: "log/tiny_agent.jsonl",       # default: none, nothing saved
  keep_for: 7,                        # default: none, keep every question
  recorders: []                       # default: []
)
```

Without that require, the agent answers the same and tells nothing: no
`run.story`, no `TinyAgent.narrate`.

| Key | Default | Read by | What it does |
|---|---|---|---|
| `provider` | none | `Providers.build` | Which adapter to build. Only `"anthropic"` exists; a string or a symbol. |
| `api_key` | `ENV["ANTHROPIC_API_KEY"]` | the Anthropic adapter | The API key. Blank counts as missing. |
| `model` | none, required | the Anthropic adapter | The model id sent with every request. |
| `max_tokens` | `16_000` | the Anthropic adapter | The most tokens one reply may use. A reply that hits it ends the question as `:truncated`. |
| `max_calls` | `6` | `Agent::Run::TurnLimit` | The most model calls for one question. A question that needs more ends as `:turn_limit`. |
| `max_result_bytes` | `12_000` | `Agent::Run::ResultCap` | The most bytes of one tool result sent to the model; a longer one is cut and ends with `[cut: showing the first 12000 of N bytes]`, with your number in place of 12000. |
| `deadline` | `75` | `Agent::Run::Deadline` | The seconds one question may take in all: every model call and tool run together. Each model call gets the time left as its timeout; with none left, the question ends as `:timed_out`. See [Limits of the deadline](#limits-of-the-deadline). |
| `llm` | none | `TinyAgent.configure` | An adapter already built, used instead of `provider`. Meant for tests. Only `max_calls`, `deadline`, `max_result_bytes` and `pricing` may go with it. |
| `pricing` | none | `Usage#cost` | What you pay per million input and output tokens, keyed like `Usage`: `input_tokens`, `output_tokens`. Without it, stories have no cost. |
| `log` (Storytelling) | `false` | `Recorders::Log` | `true` writes the [story](#seeing-what-happened) of each question to `logger`. |
| `logger` (Storytelling) | `Logger.new($stdout)`; `Rails.logger` in Rails | `Recorders::Log` | Where `log` writes. |
| `file` (Storytelling) | none | `Recorders::JsonLines` | A file to save every question in, one JSON line each. |
| `keep_for` (Storytelling) | none | `Recorders::JsonLines` | Days to keep saved questions. Older ones are deleted on the next save. Needs `file`. |
| `recorders` (Storytelling) | `[]` | the script, when each question ends | More recorders: any objects with `record(told)`. |

`configure` keeps `max_calls`, `deadline`, `max_result_bytes` and `pricing` for itself and passes every
other key to the adapter, so a key the adapter does not take, such as a typo, raises an
`ArgumentError` at boot.

### Errors at boot

All of them are raised by `TinyAgent.configure`, so a misconfigured app does
not start, rather than failing on its first question.

| Error | When | Message |
|---|---|---|
| `TinyAgent::Providers::MissingApiKey` | No `api_key` and no `ANTHROPIC_API_KEY` | `ANTHROPIC_API_KEY is not set: export it or pass api_key: to the anthropic provider` |
| `TinyAgent::Providers::MissingDependency` | The `anthropic` gem is not in the Gemfile | `add gem "anthropic" to your Gemfile to use provider "anthropic"` |
| `TinyAgent::Providers::UnknownProvider` | `provider` is missing or not `anthropic` | `unknown provider "openai"; available: anthropic` |
| `ArgumentError` | A key no one takes, or `model` missing | `unknown keyword: :temprature`, `missing keyword: :model` |
| `ArgumentError` | `llm:` together with `provider` or its settings | `llm: replaces the provider settings; remove provider, model` |
| `ArgumentError` | `keep_for` without `file` | `keep_for: needs file: to know which file to clean` |

And one later: `TinyAgent.agent` before `configure` raises `TinyAgent::NotConfigured` (`call TinyAgent.configure first`).

## Writing tools

A tool is a subclass of `TinyAgent::Tool` in a top-level `Tools` module.
That module is the convention: there is nothing to register. Every
`TinyAgent::Tool` subclass defined directly in it is offered to the model,
in order of tool name. An app with no `Tools` module gets an agent with no
tools.

A tool defines four methods, and says whether it only reads:

| Method | Returns | Used for |
|---|---|---|
| `read_only?` | `true` for a tool that only reads | Without it the tool writes: the model can only propose it (see [Tools that write](#tools-that-write)). |
| `name` | String, snake_case | What the model calls the tool by. |
| `description` | String | What the model reads to decide when to use it. Write it for the model. |
| `input_schema` | Hash, a JSON Schema object | The parameters the model must send. |
| `call(input)` | Anything | The work. The return value is sent to the model as text, with `to_s`. |

```ruby
module Tools
  class GetCategoryTotal < TinyAgent::Tool
    TOTALS = {7 => 132.40, 3 => 900.00}

    def read_only? = true
    def name = "get_category_total"
    def description = "Total spent in one category, given the category id."

    def input_schema
      {type: "object",
       properties: {category_id: {type: "integer", description: "3 is rent, 7 is groceries"}},
       required: ["category_id"]}
    end

    def call(input)
      TOTALS.fetch(input[:category_id]) # input has symbol keys
    end
  end
end
```

Rules worth knowing:

- **Built with no arguments.** The toolbox calls `new` on each class, so a
  tool cannot take constructor arguments. Read what it needs inside `call`.
- **Errors go to the model.** If `call` raises a `StandardError` (like
  `KeyError` above), the model gets `Error: <message>` as an error result
  and the question goes on: the model can try again or explain.
- **A missing method fails loudly.** The base class raises
  `NotImplementedError` for any of the four methods a subclass did not
  define. It is not a `StandardError`, so it is not sent to the model: it
  stops the question, because the bug is in your code.
- **An unknown tool name** (one the model made up) also becomes an error
  result: `Error: unknown tool <name>`.
- **Only declared input arrives.** Keys the model sends that `input_schema`
  does not list under `properties` are dropped before `call`, or before a
  proposal: a `user_id` or `admin: true` the model made up never reaches it.

### Tools that write

A tool that changes data (creates, deletes, sends, pays) never runs from
the model. When the model asks for it, the loop makes a `Proposal`, with
the tool's name, the input and the question's owner, and the model reads,
in place of a result, that the proposal was created, that nothing has
changed yet, and that the user must confirm it. Without that text the
model would tell the user it was done. The app shows the proposal; only
after the user confirms does the app run it, with `TinyAgent::Confirmation`.

This is control flow, not an instruction in the prompt: there is no path
of code from the model to a write. The loop reaches tools through one
method, `Toolbox#run`, and for a tool that writes it returns before the
line that runs one:

```ruby
def run(call, owner: nil)
  tool = find(call.name)
  call = call.with(input: tool.permitted(call.input))
  return propose(tool, call, owner) unless tool.read_only?
  tool.result_for(call)
end
```

Nothing in `Run`, `Agent` or `Toolbox` names `Confirmation`; a test reads
their source to make sure.

A tool writes unless it says `read_only? = true`: forgetting to say so
makes a reading tool ask for confirmation, which is a nuisance; the other
way round, a forgotten write would run at once. A tool that writes defines:

| Method | Used for |
|---|---|
| `call(input, owner:)` | The work, run only by `Confirmation`. `owner` is who confirmed. |
| `owns?(input, owner:)` | Whether what `input` points at belongs to `owner`. Asked when the model proposes (a target that is not the owner's gives the model an error, and no proposal) and again just before it runs, since the data may have changed in between. Defaults to `true`: define it whenever `input` points at something owned. |

```ruby
module Tools
  class DeleteExpense < TinyAgent::Tool
    def name = "delete_expense"
    def description = "Deletes one of the user's expenses, by its id."
    def input_schema = {type: "object", properties: {id: {type: "integer"}}, required: ["id"]}

    def owns?(input, owner:) = Expense.exists?(id: input[:id], user_id: owner)

    def call(input, owner:)
      Expense.where(id: input[:id], user_id: owner).destroy_all
      "Deleted expense #{input[:id]}."
    end
  end
end
```

In Rails, [the generator](#the-tool-generator) writes the skeleton for you.

## Asking questions

### One question

```ruby
result = TinyAgent.agent.ask("How much did I spend on rent?")
```

`ask(question, owner:)` returns a `TinyAgent::Result` with `status`, `text`,
`proposals` (the writes the model proposed, see [Confirming a
proposal](#confirming-a-proposal)) and, for a provider failure, `failure`.
`owner` is who the question is asked for, such as the signed-in user's id:
the app gives it, never the model.

| `status` | Meaning | `text` |
|---|---|---|
| `:ok` | The model answered. The only status that gives `proposals`. | The answer. |
| `:truncated` | The answer hit `max_tokens`. No tools ran. | The partial answer. |
| `:refused` | The model declined to answer. | `""` |
| `:turn_limit` | The model still wanted tools after `max_calls` calls. | `""` |
| `:timed_out` | The `deadline` passed before the next step, or the model call timed out. Tools the last reply asked for did not run. | `""` |
| `:provider_error` | The call to the provider failed. `failure` says how (`:busy`, `:unavailable`, `:rejected`, `:failed`), and `retryable?` whether asking again later may help. No tool runs after it. | `""` |
| `:unexpected_stop` | The model stopped for a reason the gem does not know. | `""` |

`TinyAgent.agent` builds an `Agent` with the configured adapter and the
current tools. By default the agent keeps no state of a question, so it
can answer any number of them, even at the same time. It is rebuilt on each
call so that, in development, a reloaded tool is picked up.

To see what happened inside a question, build its `Run` yourself:

```ruby
run = TinyAgent.agent.run("How much did I spend on rent?")
run.call     # => the Result
run.messages # => the question, each tool turn, and the answer
run.turns    # => how many times the model was called
run.story    # => the question told in plain English: every step, its time and tokens (see below)
```

### Confirming a proposal

```ruby
result = TinyAgent.agent.ask("Delete my rent expense", owner: current_user.id)
result.proposals # => [#<data TinyAgent::Proposal id="p_...", owner=42, tool="delete_expense", input={id: 1}, ...>]
```

Show each proposal to the user, clearly: what will happen, to what. When
the user confirms, in a later request:

```ruby
# store: the one given to TinyAgent.configure(proposals:)
confirmation = TinyAgent::Confirmation.new(toolbox: TinyAgent::Toolbox.from_namespace(Tools), proposals: store)
execution = confirmation.call(params[:proposal_id], owner: current_user.id)
execution.status # => :done, :refused or :failed
execution.reason # => for :refused: :not_found, :wrong_owner, :already_taken or :not_owned
execution.text   # => what the tool returned, or a plain sentence when it failed
```

`call` never raises for these: an action that raised is `:failed` with a
plain text, and its message goes only to the confirmation's story. It does,
in order:

1. **Takes** the proposal from the store: only its owner can, and only
   once. It is marked taken before the action runs, not after, so a second
   confirmation (a double click, a retried request) finds it taken and the
   action runs once.
2. **Asks `owns?` again**, with the input filtered by the schema once more.
3. **Runs** `call(input, owner:)`.

Only a question that ends `:ok` gives proposals: after a deadline, an error,
the call limit or a cut-off answer, the user never got the explanation of
what they would confirm, so its proposals are dropped and never saved.

**Where proposals wait.** The question and the confirmation are two
requests, so proposals are saved in a store: `TinyAgent::Proposals::Memory`
by default, one per `TinyAgent.configure`. Plug your own with
`TinyAgent.configure(..., proposals: store)` or `Agent.new(proposals:)`; a
store is any object with `save(proposal)` and `take(id, owner:)`, which
returns the proposal, now taken, or `:not_found`, `:wrong_owner` or
`:already_taken`. The gem has no database store. In one, `take` is a single
update guarded by the pending state, which says whether it got the row:

```sql
UPDATE proposals SET status = 'taken', taken_at = now()
WHERE id = $1 AND owner_id = $2 AND status = 'pending'
RETURNING *;
```

No row back means someone else took it, or it is not this owner's; two
confirmations at once cannot both get it.

**What this does not solve:**

- The confirmation is only as good as the screen: an app that shows the
  proposal vaguely gets a user who confirms without knowing what.
- `Proposals::Memory` lives in one process: it does not work with more
  than one.
- Proposals never expire.
- The most dangerous actions should not be tools at all.

### A conversation

`ask` starts from nothing each time. For a chat, where a question builds on
the previous ones, ask for an agent with `keep: true`:

```ruby
chat = TinyAgent.agent(keep: true)
chat.ask("How much did I spend on rent?").text # => "900.00"
chat.ask("And on groceries?").text             # => "132.40"
chat.messages # => the questions, tool turns and answers so far
```

Each `ask` sends the whole history so far. A question that does not end
`:ok` is left out of it: the next question goes on from the last good
answer. Such an agent holds the chat's state, so use one per chat, never
one for the whole app. The history lives in memory; keeping it across HTTP
requests is up to the app (see [Exercises](#exercises)). Without
`keep: true`, `messages` is always empty.

How the pieces compare to a chat app:

| In a chat app | In tiny_agent |
|---|---|
| The app and its connection, set up once | The adapter built by `TinyAgent.configure` |
| A session | `TinyAgent.agent(keep: true)` |
| One message and its answer | `agent.ask`, which runs one `Agent::Run` |
| The model calling tools until it answers | The loop in `Run#call` |

## Seeing what happened

With `require "tiny_agent/storytelling"` (see [Configuration](#configuration)),
every question is told as a **story**: each model call and tool run, in
order, with how long it took and the tokens it used, then how the question
ended, in plain English:

```ruby
run = TinyAgent.agent.run("What is my balance?")
run.call
puts run.story
```

```
Question: "What is my balance?"
Answer: "Your balance is 1,032.40."

1. Asked the model (301 ms, 620 tokens in, 30 out). It asked to run get_balance.
2. Ran get_balance {} (0 ms): 1032.4
3. Asked the model (301 ms, 663 tokens in, 22 out). It answered: "Your balance is 1,032.40."

Took 602 ms; model calls: 2, tool turns: 1, tokens: 1,283 in, 52 out, cost: $0.0046.
```

The last line, the footer, sums the question up; the cost appears in it
only when `pricing` is configured. The second line says
how the question ended: `Answer:`, `Cut off at the token limit`, `The model
refused`, `Stopped after 6 model calls`, `The provider failed (rejected).`, or
`Failed: IOError: ...` when the question raised. A tool that failed reads
`Ran ... It failed: ...`; a failed model call reads `The provider failed
(unavailable; worth asking again): ...` with the provider's own message,
which the `Result` never holds. Texts
longer than 200 characters are cut in the story; what is saved keeps them whole.

### Behind the story

`run.story` is a `String`. What it was told from stays out of the way, in
`run.story.told`, for when the words are not enough: `question`, `status`,
`duration`, `usage` (a `Usage`, the sum of every model call's; `usage.cost`
is nil without pricing), `steps` (each a `Storytelling::Call`), `value` (the
`Result`) and `to_h`, a plain hash ready for JSON.

### Narrate a block

To see what some code did, wrap it in `TinyAgent.narrate`. Every question
asked inside the block is heard, whoever asks it, with nothing to configure
and nothing to change in that code:

```ruby
narration = TinyAgent.narrate do
  TinyAgent.agent.ask("What is my balance?")
  TinyAgent.agent.ask("How much did I spend on rent?")
end

puts narration     # each question's story, then "In total: questions: 2, 1.9 s, tokens: 2,090 in, 85 out, cost: $0.0086."
narration.stories          # each question's story, in order
narration.total(:usage).cost # every question's tokens, priced; nil without pricing
narration.value    # what the block returned
```

Every `Run` publishes its story when it ends, so a run built with
`agent.run` is heard as well as `ask`. `narrate` listens with
`Storytelling.listen`, which knows nothing about agents. The
listeners live in fiber storage, so in a web server each request hears only
its own questions, and a thread started inside the block is heard too.
Blocks may nest: each hears what happens inside it. A question that raises
is heard before the error goes on.

### Recorders: where stories go

Each finished question goes to the configured **recorders**, also when it
raised. A recorder is any object with `record(told)`, given what the story
was told from (`told.story` is its text). The three
below come from `Storytelling::Recorders`, which work for any subject;
`Storytelling.configure(TinyAgent, ...)` sets them up for the agent:

| Recorder | Turned on by | What it does |
|---|---|---|
| `Storytelling::Recorders::Log` | `log: true` | Writes each story to `logger`, tagged `[tiny_agent]`: `info` when the question ended `:ok`, `warn` otherwise. The verbose mode. |
| `Storytelling::Recorders::JsonLines` | `file: "log/tiny_agent.jsonl"` | Saves each question as one line of JSON, `{"recorded_at": ..., "record": told.to_h}`. With `keep_for: 7`, each save deletes the lines recorded more than 7 days ago. |
| `Storytelling::Recorders::Memory` | `recorders: [memory]` | Keeps the last 100 in memory (`limit:` to change), for the console and tests. |

```ruby
memory = Storytelling::Recorders::Memory.new
Storytelling.configure(TinyAgent,
  log: true, file: "log/tiny_agent.jsonl", keep_for: 7, recorders: [memory])

TinyAgent.agent.ask("What is my balance?") # the story is logged and saved
memory.last.usage.cost                      # => 0.004629

# Later, read the saved questions back:
saved = Storytelling::Recorders::JsonLines.new("log/tiny_agent.jsonl", load: TinyAgent::Agent::Run::Told.method(:from_h)).records
saved.sum { |told| told.usage&.cost.to_f }
saved.select { |told| told.status != :ok }.each { |told| puts told.story }
```

To keep them somewhere else, such as a database table, write your own
recorder:

```ruby
class QuestionRecord < ApplicationRecord # question:string, status:string, cost:decimal, story:text, data:json
  def self.record(told)
    create!(question: told.question, status: told.status, cost: told.usage&.cost, story: told.story, data: told.to_h)
  end
end

```

Outside Rails, pass it as `recorders: [QuestionRecord]`. In
`config/tiny_agent.yml`, which cannot hold objects, give class names:
`recorders: [QuestionRecord]` there is read as a string and the Railtie looks
the class up.

A recorder that raises does not break the answer: the agent warns
(`storytelling: QuestionRecord could not record a TinyAgent::Agent::Run::Told: ...`) and goes on.
Retention for your own recorder is yours, for example a job that deletes
old rows.

Limits worth knowing:

- **Prices are yours.** The gem ships no price table: prices change and
  differ by model. The numbers above are only an example.
- **Prompt-cache tokens are not counted.** They are billed at other rates,
  which `Usage#cost` does not model.
- **`JsonLines` is for one process.** A lock keeps the threads of one
  process from writing at once, and each save rewrites the file through a
  temporary one, so a reader never sees half a file. Several processes
  (Puma workers, a job runner) writing the same file are not coordinated:
  use a database recorder there.
- **Retention runs on save.** Old questions are deleted when a new one is
  saved, not on a timer. Each save reads and rewrites the whole file, which
  is fine for a study gem and slow for thousands of questions a day.
- **Every run is recorded.** The script records each run when it ends,
  whether `ask` or your own `agent.run(...).call` started it.

## Rails

Add the gems:

```ruby
gem "storytelling", path: "../storytelling" # until it is published
gem "tiny_agent", path: "../tiny-agent"
gem "anthropic"
```

Create `config/tiny_agent.yml`:

```yaml
shared:
  provider: anthropic
  api_key: <%= ENV["ANTHROPIC_API_KEY"] %>
  model: claude-sonnet-5-5
  max_tokens: 16000
  max_calls: 6
  deadline: 75
  max_result_bytes: 12000
  pricing:
    input_tokens: 3.0
    output_tokens: 15.0
  telling:
    log: true
    file: log/tiny_agent.jsonl
    keep_for: 7

test:
  api_key: not-used-in-tests
  telling:
    log: false
```

The keys are those of [`configure`](#configuration), with the same defaults,
so only `provider` and `model` are required; those under `telling:` go to
`Storytelling.configure(TinyAgent, ...)`. Without a `telling:` section, nothing is
told. Rails' `config_for` merges
`shared` into the current environment's section. Notes:

- **Test environment.** The app stops at boot without a key, so give tests
  a placeholder one. Tests should fake the adapter, never reach the API.
- **Credentials.** To read the key from Rails credentials:
  `api_key: <%= Rails.application.credentials.dig(:anthropic, :api_key) %>`.
- **Traces.** `log: true` writes the stories to `Rails.logger`, so they
  appear in `log/development.log`. A `file` path is relative to the app's
  root. Turning `log` off in tests keeps the test log short.
- **No file, no setup.** Without `config/tiny_agent.yml` the gem does
  nothing at boot, and the app calls `TinyAgent.configure` itself.

Put tools in `app/models/tools/`, one class per file, in the `Tools` module:
`app/models/tools/get_balance.rb` defines `Tools::GetBalance`.

What the gem's Railtie does, in `config.to_prepare` (at boot, and again
after each code reload in development):

1. Returns if `config/tiny_agent.yml` does not exist.
2. Calls `TinyAgent.configure(**Rails.application.config_for(:tiny_agent))`,
   without the `telling:` section.
3. With a `telling:` section, requires `tiny_agent/storytelling` and calls
   `Storytelling.configure(TinyAgent, logger: Rails.logger, **telling)`, with
   `file` made relative to the app's root and each name in `recorders`
   turned into its class.
4. Eager loads the `Tools` namespace. Zeitwerk loads a class only when it is
   first used, and the toolbox can only find classes that are loaded.

Then, anywhere in the app. For a JSON endpoint:

```ruby
class QuestionsController < ActionController::API
  def create
    result = TinyAgent.agent.ask(params.require(:question))
    render json: {status: result.status, text: result.text}
  end
end
```

It inherits from `ActionController::API` on purpose. In a full Rails app,
`ApplicationController` checks a CSRF token on every POST, so a client
without one, like `curl`, gets `422`. From a form in your own pages,
`ApplicationController` is the right parent.

## The tool generator

```
bin/rails generate tiny_agent:tool NAME [--description=TEXT] [--params=PARAM ...]
```

It writes two files:

| File | Contents |
|---|---|
| `app/models/tools/NAME.rb` | `Tools::Name < TinyAgent::Tool` with `name`, `description`, `input_schema` and a `call` to write. |
| `test/models/tools/NAME_test.rb` | A test that the tool is offered under its name, and a skipped test for `call`. |

### Options

| Option | Format | When left out |
|---|---|---|
| `NAME` | snake_case or CamelCase: `get_balance`, `GetBalance` | Required. |
| `--description` | Text | Asked in the terminal. |
| `--params` | One or more `name:type[:required][:description]` | Asked in the terminal, one parameter at a time. |

Each parameter in `--params`:

- **`name`**: snake_case, like `category_id`.
- **`type`**: one of `string`, `integer`, `number`, `boolean`.
- **`required`**: the word `required`, or empty for an optional parameter.
- **`description`**: optional; everything after the third colon, so it may
  contain colons. Without it, the schema has no `description` for that
  parameter.

| Spec | Gives |
|---|---|
| `month:string` | optional, no description |
| `category_id:integer:required` | required, no description |
| `category_id:integer:required:Id from find_category` | required, with a description |
| `note:string::Free text, like: rent` | optional, with a description |

A wrong name, type or third part stops the generator before it writes
anything, with a message that says what to fix.

### Interactive mode

Run in a terminal, the generator asks for whatever was not given as an
option:

```
$ bin/rails generate tiny_agent:tool get_category_total
Description (what the model reads): Total spent in one category.
Add a parameter? (y/n) y
  Name: category_id
  Type: [string, integer, number, boolean] integer
  Description (optional): Id from find_category
  Required? (y/n) y
Add a parameter? (y/n) n
      create  app/models/tools/get_category_total.rb
      create  test/models/tools/get_category_total_test.rb
```

Without a terminal (a script, CI) it asks nothing: the description becomes
`TODO: describe what NAME does.` and the tool has no parameters unless
`--params` gives them. An empty answer to the description gives the same
placeholder.

### What it writes

```
bin/rails generate tiny_agent:tool get_category_total \
  --description "Total spent in one category." \
  --params "category_id:integer:required:Id from find_category" month:string
```

```ruby
# app/models/tools/get_category_total.rb
module Tools
  class GetCategoryTotal < TinyAgent::Tool
    def name
      "get_category_total"
    end

    def description
      "Total spent in one category."
    end

    def input_schema
      {type: "object", properties: {category_id: {type: "integer", description: "Id from find_category"}, month: {type: "string"}}, required: ["category_id"]}
    end

    # input is a hash with symbol keys: :category_id, :month.
    # The return value goes back to the model as text. Until this method is
    # written, calling the tool gives the model an error result.
    def call(input)
      raise "get_category_total is not implemented yet"
    end
  end
end
```

```ruby
# test/models/tools/get_category_total_test.rb
require "test_helper"

class Tools::GetCategoryTotalTest < ActiveSupport::TestCase
  test "is offered to the model as get_category_total" do
    assert_equal "get_category_total", Tools::GetCategoryTotal.new.definition[:name]
  end

  test "call" do
    skip "write Tools::GetCategoryTotal#call, then test what it returns"
  end
end
```

The generated `call` raises a plain error rather than `NotImplementedError`,
so a model that calls the tool before you write it gets an error result
instead of stopping the question.

The generated tool does not say `read_only?`, so it writes: the model can
only propose it. Add `def read_only? = true` to a tool that only reads, or
`owns?` and `call(input, owner:)` to one that writes (see [Tools that
write](#tools-that-write)).

The usual Rails generator options work too: `--pretend` shows what would be
written, `--force` overwrites, `--skip` keeps existing files, and
`bin/rails destroy tiny_agent:tool NAME` removes both files.

## A Rails app in one file

[`examples/rails_app.rb`](examples/rails_app.rb) is the smallest Rails app
that uses the gem, in 54 lines: one tool, one route, one controller
action and the configuration with its defaults. It installs its own gems
with `bundler/inline`, so it needs no Gemfile.

```
export ANTHROPIC_API_KEY=...
ruby examples/rails_app.rb
curl localhost:3000/ask -d "question=What is my balance?"
# => {"status":"ok","text":"Your balance is 1,032.40."}
```

With `log: true`, the server prints the story of each question: its steps,
time and tokens. It calls the real API, so each question costs tokens. Without the key it
stops at boot with `MissingApiKey`. With no `config/` folder the Railtie
does nothing, so the file calls `TinyAgent.configure` itself, after
`App.initialize!`.

Requiring the file from another script loads the app without starting the
server. That is how to try it with a fake adapter, without the API:

```ruby
require_relative "examples/rails_app" # needs a key, even a dummy one
TinyAgent.configure(llm: my_fake_llm)
Rack::MockRequest.new(App).post("/ask", params: {question: "Balance?"}, "HTTP_HOST" => "localhost")
```

`HTTP_HOST` is needed because Rails, in development, answers only requests
for `localhost`; a mock request is for `example.org` by default.

## Watching it run

[`examples/expenses.rb`](examples/expenses.rb) is household expenses: reading
the balance and listing expenses run at once; adding or deleting one comes
back as a proposal, which its console runs only after you type `yes`. It is
the one place in the repository that calls `Confirmation`.

```
ruby examples/expenses.rb
```

[`examples/client.rb`](examples/client.rb) is a budget assistant in the
terminal, with three tools and a pretend model that picks them by the words
in the question. It needs no key and calls no API.

```
ruby examples/client.rb          # four questions, one after the other
ruby examples/client.rb --chat   # type your own; an empty line ends
```

As each question runs, it prints every model call and tool result live,
then the question's story, then a total of time and cost. Its `Narrated`
class wraps the model to print those lines: it has `chat(messages:, tools:)`
too, so the agent cannot tell it from an adapter. Each question runs inside
`TinyAgent.narrate`, and the whole session inside another, for the total. `--real` asks Claude
instead, with `ANTHROPIC_API_KEY` set; that one costs tokens.

## API reference

### `TinyAgent`

| Method | Returns |
|---|---|
| `configure(provider:, max_calls: 6, deadline: 75, max_result_bytes: 12_000, pricing: nil, proposals: Proposals::Memory.new, **provider_options)`, or `llm:` instead of `provider:` and its options | Sets up the gem. See [Configuration](#configuration); `proposals` is where every agent saves its proposals. |
| `agent(keep: false)` | A new `Agent` with the configured adapter and the current tools. |
| `narrate { ... }` | A narration of every question asked in the block: `stories` (each question's text), `value`, `duration`, `total(:usage)` (and its `.cost`), `to_s`. Made by the script, after `require "tiny_agent/storytelling"`. |
| `Storytelling.configure(TinyAgent, log: false, logger: nil, file: nil, keep_for: nil, recorders: [])` | How questions are logged and saved; from the storytelling gem, once the script is required. |
| `tools_module` | The `Tools` module, or `nil` when the app has none. |
| `TOOLS_MODULE` | `:Tools`, the name of that module. |

### `TinyAgent::Agent`

| Method | Returns |
|---|---|
| `new(llm:, toolbox: Toolbox.new([]), keep: false, proposals: Proposals::Memory.new, max_calls: 6, deadline: 75, max_result_bytes: 12_000)` | An agent; all but `keep` and `proposals` become its `setup`, a `Run::Setup`, with `max_calls`, `deadline` and `max_result_bytes` as its `Limits`. `llm` is any object with `chat(messages:, tools:, timeout:)` returning a `Response`; `timeout` is the seconds left for that call. |
| `ask(question, owner: nil)` | A `Result`, asked for `owner`; its proposals are saved in `proposals`. With `keep: true`, the question is sent after `messages`, and it and its answer are added to `messages` when the status is `:ok`. Hands the story's record to every recorder, also when the question raises. |
| `run(question, history: History.new, owner: nil)` | An `Agent::Run`, not started. `history` is the earlier messages to send before the question. |
| `history` | The conversation, a `History`. Always empty without `keep: true`. |
| `messages` | `history.to_a`: its messages, a frozen array. |
| `setup` | The `Run::Setup` every question of this agent shares. |

### `TinyAgent::Agent::Run`

| Method | Returns |
|---|---|
| `new(question, setup:, history: History.new)` | A run for one question, not started. `setup` is what the agent's questions share; `question` and `history` are this run's own. |
| `call` | A `Result`. Runs the loop once; call it once. |
| `history` | This question's `History`, the earlier messages included, as far as the run has gone. |
| `messages` | `history.to_a`. |
| `turns` | How many times the model was called. |
| `story` | This question told in plain English, a `String`, as far as the run has gone; `story.told` is the record behind it. |

### `TinyAgent::History`

The messages of a conversation, in order, as an immutable value: each
method returns a new `History`, so one can be handed out without anyone
changing it from outside.

| Method | Returns |
|---|---|
| `new(messages = [])` | A history of these messages, copied and frozen. |
| `ask(question)` | It, plus a `Message::User`. |
| `tool_turn(response, results)` | It, plus the `Message::Assistant` with the tools asked for and the `Message::Tool` with their results: always together, since an API refuses a tool call with no result after it. |
| `answer(response)` | It, plus the final `Message::Assistant`. |
| `to_a`, `each`, `size` | Its messages, a frozen array; it is `Enumerable`. |

### Messages

Every message in a history is one of three types, one per role, in
`lib/tiny_agent/message.rb`:

```ruby
Message::User.new(text: "How much did I spend on rent?")
Message::Assistant.new(text: "", tool_calls: [ToolCall, ...])   # both default to empty
Message::Tool.new(results: [ToolResult, ...])                   # one per ToolCall before it
```

They are `Data`: a misspelled field raises `ArgumentError` where the
message is built, and a field the role does not have raises
`NoMethodError` where it is read. Each adapter matches them by type
(`in Message::Tool(results:)`), so anything else is refused there.

### `TinyAgent::Agent::Run::Setup`

`Data.define(:llm, :toolbox, :limits, :clock)`, with defaults `Toolbox.new([])`, `Limits.new` and `Clock`: what every question of an agent shares. `clock` answers `call` (now) and `sleep(seconds)`; tests pass a fake one.

### `TinyAgent::Agent::Limits`

`Data.define(:max_calls, :deadline, :max_result_bytes)`, with defaults `6`, `75` and `12_000`: how far one question may go.

### Value types

| Type | Fields |
|---|---|
| `Result` | `status`, `text`, `failure`, `proposals` (see [the status table](#one-question)); `retryable?`. |
| `Proposal` | `id`, `owner`, `tool`, `input`, `tool_call_id`; `result`, the `ToolResult` the model reads in its place. |
| `Response` | `stop` (`:done`, `:tool_use`, `:truncated`, `:refused` or `:other`), `text` (default `""`), `tool_calls` (default `[]`), `usage` (default `Usage.none`). What an adapter returns for one model call. |
| `ToolCall` | `id`, `name`, `input`. One tool the model asked to run. |
| `ToolResult` | `tool_call_id`, `content`, `error` (default `false`). The answer to one `ToolCall`. |
| `ToolTurn` | `calls` and `results` (the tools that ran), `proposals` (the writes, not run); `failed` (any result an error), `outcome` (`:ran`, `:failed` or `:proposed`), `answers(tool_calls)` (what the model reads, one per call, in its order), `capped(max_bytes)`. One tool turn, as `Toolbox#run_all` returns it. |
| `Usage` | `input_tokens`, `output_tokens`, `cost` (dollars at the configured `pricing`, or nil); `Usage.none`. The tokens of one model call, or a sum of them, as plain data. |

### Traces

| Class | Methods |
|---|---|
| `Run::Told` | The record behind each story, made by the script and hidden: a `Storytelling::Chronicle` with `question`, `history_size`, `usage` (with its `cost`), `steps`, `status`, `value`, `duration`, `to_h` and `from_h`. Reached through `run.story.told`, or given to recorders. |
| `lib/tiny_agent/storytelling/run.rb` | The script, the only file that knows storytelling: it tells `run.story`, defines `TinyAgent.narrate`, and records each question. |

`Storytelling.tell`, `Narrated`, `Chronicle`, `Story`, `Narrator`, `Narration`, `listen`,
`publish` and the recorders come from the storytelling gem: see [its README](https://github.com/offjeff91/storytelling#under-the-script).

### Tools

| Class | Methods |
|---|---|
| `Tool` | `name`, `description`, `input_schema`, `call(input)` to define, or for a write `call(input, owner:)` and `owns?(input, owner:)`; `read_only?` (`false` unless defined), `permitted(input)` (only the names in the schema), `definition` (the gem's hash, `{name:, description:, input_schema:}`, which each adapter translates to its API) and `result_for(tool_call)` (a `ToolResult`, never raises a `StandardError`). |
| `MissingTool` | A `Tool` for a name the model made up; its `call` raises `unknown tool <name>`. |
| `Toolbox` | `Toolbox.from_namespace(Tools)`, `new(tools)`, `definitions`, `find(name)` (a `MissingTool` when not found), `run(call, owner: nil)` (its `ToolResult`, or a `Proposal` for a write: the only way the loop reaches a tool), `run_all(calls, owner: nil)` (a `ToolTurn`). |
| `Confirmation` | `new(toolbox:, proposals:)`, `call(id, owner:)`: an `Execution`, with `status` (`:done`, `:refused`, `:failed`), `reason` and `text`. Never called by the loop. |
| `Proposals::Memory` | `save(proposal)`, `take(id, owner:)`. The default store, in one process's memory. |

### Providers

| Name | What it is |
|---|---|
| `Providers.build(name, **options)` | Builds the adapter for `name`. |
| `Providers::Anthropic.new(model:, max_tokens: 16_000, api_key: nil, client: nil)` | The Anthropic adapter. `client` is for tests: anything with `messages.create`; with it, no key is needed. `chat(..., timeout:)` sends `request_options: {timeout:, max_retries: 0}`: the SDK's limit is per attempt and it retries twice by default, so the SDK's retries are off and one call cannot outlast the time left. The SDK's errors become the gem's, below; nothing outside the adapter knows them. |
| `UnknownProvider`, `MissingDependency`, `MissingApiKey` | The errors in [Errors at boot](#errors-at-boot). |
| `Error` | What an adapter raises when a call fails: `kind`, `retryable?` (the kind is in `Providers::RETRYABLE`), `failure` (a `Failure`), and the provider's message. Also, on its own, a reply the SDK could not read (`ConversionError`): kind `:failed`. |
| `Busy` | Too many requests or overloaded (429, 529); `retry_after` is the seconds it asked to wait, or `nil`. Retryable. The run asks again within the deadline. |
| `Unavailable` | The network failed (`APIConnectionError`), or the server did (5xx, 408, 409). Retryable. |
| `Timeout` | The call ran out of time (`APITimeoutError`). Retryable; the question ends `:timed_out`. |
| `Rejected` | Any other status: a bad key, no permission, a malformed request (400, 401, 403, 404, 422...). Not retryable. |
| `Failure` | `kind`, `retryable`, `detail`: what the story keeps of a failure. |

## How it works

### Reading order

Read the files in this order; each builds on the previous ones.

| File | What it teaches |
|---|---|
| `lib/tiny_agent/response.rb` | The gem's own vocabulary: `Response`, with `ToolCall` and `ToolResult` in `tools/`. Nothing else in the loop knows a provider's format. |
| `lib/tiny_agent/tools/tool.rb` | An abstract base class. A tool defines `name`, `description`, `input_schema` and `call(input)`; the base turns failures into error results. |
| `lib/tiny_agent/tools/missing_tool.rb` | The Null Object pattern: what the toolbox returns for a tool name the model made up. |
| `lib/tiny_agent/tools/toolbox.rb` | Finding a tool by name, discovering every tool in a module by reflection, and `run`, the one way to a tool, which turns a write into a `Proposal`. |
| `lib/tiny_agent/tools/proposal.rb`, `proposals/memory.rb`, `confirmation.rb` | A write the model proposed, where it waits, and the separate path that runs it after the user confirms. |
| `lib/tiny_agent/agent/run.rb` | **The loop.** One run per question: call the model, run tools, record history, repeat. |
| `lib/tiny_agent/agent/run/` | **The limits**, one module each, prepended to `Run`: `provider_failure.rb`, `deadline.rb`, `busy_retry.rb`, `turn_limit.rb`, `result_cap.rb`. |
| `lib/tiny_agent/result.rb` | Why the loop stopped, as a status the caller can act on. |
| `lib/tiny_agent/agent.rb` | The configuration: adapter, tools, limits, and whether questions share a history. Builds a run per question and hands its story to the recorders. |
| `lib/tiny_agent/usage.rb` | Tokens as the provider reports them in each `Response`. |
| `lib/tiny_agent/storytelling/run.rb` | **Everything told, in one script.** Which method of `Run` is the story, which are its steps, what each response, tool result and status reads like. |
| `lib/tiny_agent/providers/anthropic.rb`, `anthropic/` | An adapter: `Request` translates the gem's messages and tool definitions to the Anthropic Messages API, `Reply` the reply back, `Failures` the SDK's errors to the gem's. |
| `lib/tiny_agent/providers.rb` | A factory that picks an adapter by name, and loads its SDK only when used. |
| `lib/tiny_agent/configuration.rb`, `railtie.rb` | Wiring for apps, including Rails. |
| `lib/generators/tiny_agent/tool/` | The Rails generator and its templates. |

### The loop

```
ask(question)
  └─ Run.new(question, history)             messages = history + [user question]
       ├─ no time left before the deadline? ─▶ Result :timed_out
       ├─ llm.chat(messages, tools, timeout: time left) ──▶ Response
       │     provider failed? ─▶ Result :provider_error (a timeout: :timed_out)
       │
       ├─ response.stop == :tool_use and calls < max_calls ?
       │     yes ─▶ no time left? ─▶ Result :timed_out, no tools run
       │            run each ToolCall ─▶ ToolResult (a read)
       │                               └─▶ Proposal, not run (a write)
       │            record assistant + tool messages
       │            └─ back to llm.chat
       │     no  ─▶ still :tool_use ?   yes ─▶ Result :turn_limit
       │                                no  ─▶ record the answer if :done
       │                                       Result.from(response)   :ok, :truncated, :refused, :unexpected_stop
       └─ the script: the story hears how it ended, then is published
```

The loop itself is a few lines in `Agent::Run#call`, with no limit and
no telling in it:

```ruby
def call
  catch(:stop) do
    response = ask_model
    while response.tool_use?
      add_tool_turn(response, run_tools(response))
      response = ask_model
    end
    conclude(response)
  end
end
```

Each limit is a module in `lib/tiny_agent/agent/run/`, prepended to
`Run`: it sits in front of the class, so it wraps one of the loop's hooks
(`ask_model`, `chat`, `run_tools`), does its part and calls
`super`; to end the question it calls `stop(status)`:

```ruby
class Run
  # The last one prepended runs first.
  prepend ProviderFailure
  prepend Deadline
  prepend BusyRetry
  prepend TurnLimit
  prepend ResultCap
end

module TurnLimit
  def run_tools(response)
    stop(:turn_limit) if turns >= limits.max_calls
    super
  end
end
```

Each one is tested alone, in `test/run/`, over a stand-in for what it wraps.

| Module | Wraps | Does |
|---|---|---|
| `Run::ProviderFailure` | `ask_model` | Ends `:provider_error` with the failure's kind when the adapter raises a `Providers::Error`, or `:timed_out` for a `Providers::Timeout`; tells the provider's message as a `provider_failed` step. Any other error goes on raising. |
| `Run::Deadline` | `call`, `ask_model`, `run_tools`, `chat` | Starts the clock; ends `:timed_out` before a step with no time left; sends the time left as each call's `timeout`. |
| `Run::BusyRetry` | `chat` | Asks a busy model again (`Providers::Busy`), up to twice, within the deadline. |
| `Run::TurnLimit` | `run_tools` | Ends `:turn_limit` when the model still wants tools after `max_calls` calls. |
| `Run::ResultCap` | `run_tools` | Cuts each tool result of the turn with `ToolTurn#capped`. |

`Run.ancestors` shows them, in the order they run. A new limit is a new
module and one `prepend` line; the loop does not change.

The telling is in one script, `lib/tiny_agent/storytelling/run.rb`, and its
words in `lib/tiny_agent/storytelling/run.en.yml`, found by its name next to
it, like a Rails locale. The two are laid out alike: each line of the
script is a key of the texts file.

```ruby
Storytelling.tell TinyAgent::Agent::Run do
  story_for :call,                    # call:            run.story
    keep: [:question, :history_size], #                  copied from @question, @history_size
    header: true,                     #   header:        the lines above the steps
    footer: true do                   #   footer:        the lines below them
    ending by: :status                #   ending by status:   how it ended

    step :ask_model, by: :stop        #   ask_model:     by stop:
    step :run_tools, by: :failed      #   run_tools:     by failed:

    total_of ask_model: :usage        #                  usage: every model call's tokens
  end
end
```

```yaml
call:
  header: [...]                 # %{ending} in it is the line picked below
  footer: [...]                 # took, calls, tokens and cost
  ending by status:
    ok: 'Answer: "%{text}"'
  ask_model:
    by stop:
      done: 'Asked the model (%{took}, ...). It answered: "%{text}"'
  run_tools:
    by failed:
      "true": "Ran %{calls.name} %{calls.input} (%{took}). It failed: %{results.content}"
narration:
  last line: "In total: ..."
  when none: "No questions were asked."
```

The texts file has four kinds of key: a method's name (`call`, and its
steps inside it), `by <field>` (the member of the method's value that
picks the line), a value (`ok`, `done`, `"true"`; `other` for the rest),
and storytelling's words for when a line is told (`header`, `footer`, `ending`,
`last line`, `when none`). `keep` and `total_of` have no key: they are
values the texts use. `narration:` has no line: it is enough for
storytelling to define `TinyAgent.narrate { }`, on the top of
`TinyAgent::Agent::Run`.

Each `%{...}` is filled from what that method returned (the `Result`, the
`Response`, the `ToolResult`), plus `%{took}`, `%{error}` and `%{args}`.
`Storytelling.explain(TinyAgent::Agent::Run)` prints all of this from the
script itself.

`tell` checks that `call`, `ask_model` and `run_tools` exist, then
wraps them from outside (a prepended module, `Run::Narrated`). Calling
`call` starts a record behind the story (a hidden `Run::Told`) with the
fields read from the run's `@question` and `@history_size`, runs the loop, then notes how it
ended: its value, or the error, raised again so the caller still gets it.
Either way it then publishes it. Each `ask_model` and `run_tools` is
timed and kept with its raw value; the YAML turns them into words only
when someone reads `run.story`, so a question read back from the file
tells the same story. `run.story` is `nil` until `call` starts.

The story must end with its value. A `return` inside it would leave before
the story hears how it ended, so storytelling raises
`Storytelling::Narrator::Unfinished` instead. That is why the turn limit
is part of the `while` condition and not an early `return`.

### What happens when things go wrong

| Situation | Who handles it | Outcome |
|---|---|---|
| A tool raises an exception | `Tool#result_for` | An error `ToolResult` goes to the model; the loop continues. |
| The model calls a tool that does not exist | `Toolbox#find` returns a `MissingTool` | Same: an error result, the loop continues. |
| A tool subclass forgot to define `call` | Nobody, on purpose | `NotImplementedError` is not a `StandardError`, so it is not rescued and fails loudly. |
| The reply was cut off by the token limit | `Result.from` | `:truncated`, with the partial text. No tools run. |
| The model refused | `Result.from` | `:refused`. |
| The model asks for a tool that writes | `Toolbox#run` | A `Proposal`; the tool does not run. The model reads that nothing has changed yet. The app runs it with `Confirmation` after the user confirms. |
| A confirmation is wrong (another owner, twice, a target that changed hands, unknown) | `Confirmation` and the store | `:refused` with its `reason`; the action does not run. |
| A confirmed action raises | `Confirmation` | `:failed` with a plain text; the message only in the confirmation's story. |
| The model keeps asking for tools | `Agent::Run::TurnLimit` | `:turn_limit` after `max_calls` calls (6 by default). |
| The question takes too long | `Agent::Run::Deadline` | `:timed_out` once `deadline` (75 s by default) has passed, checked before each step; no further model call or tool runs. Not kept in a conversation's history. |
| A tool returns a huge result | `Agent::Run::ResultCap`, with `ToolResult#capped` | Cut at 12,000 bytes by default (`max_result_bytes`), with a note telling the model it is partial; the loop continues. |
| The provider is busy (429, 529) | `Agent::Run::BusyRetry` | Asked again up to twice (`Agent::Run::BusyRetry::MAX_RETRIES`), after the wait the server asked for, or 1 then 2 seconds; only if the pause ends before the deadline. Otherwise, as below. The story shows one model call, with the time of every try. |
| The provider fails (network, server, bad key, busy after the retries) | The adapter turns the SDK's error into a `Providers::Error`; `Agent::Run::ProviderFailure` ends the question | `:provider_error`, with `failure` and `retryable?`; no tool runs after it, and it is not kept in a conversation's history. The story tells the provider's message. The loop does not ask again on its own beyond `BusyRetry`: see [Exercises](#exercises). |
| The model call times out | Same | `:timed_out`, as when the deadline passes. |
| Our own code raises (a bug, a missing method, missing configuration) | Nobody, on purpose | The exception reaches the caller; the story ends `:error` and is recorded first. |
| A recorder raises | `Agent#ask` | A warning; the answer is returned anyway. |

### Limits of the deadline

- **A slow tool is not stopped.** The deadline is checked only between
  steps: a tool that takes a minute runs for that minute, and the question
  ends `:timed_out` after it.
- **The deadline is measured by our clock.** A model call is given the time
  left as its timeout, but the SDK gives up on its own schedule, so a call
  can run a little past the deadline before it fails. A call the SDK gives
  up on raises its timeout error, which the adapter turns into
  `Providers::Timeout`: that question ends `:timed_out` too.

### Design decisions worth discussing

These are the questions this code was shaped by. Each one has a commit in
the history that shows the change.

- **One responsibility per class.** `Agent` is configuration, `Run` is one
  execution, `Toolbox` finds tools, `Tool` runs itself and reports its own
  failure, `Result` interprets why the model stopped.
- **Its own message format.** The loop never sees `stop_reason` or
  `tool_use` blocks. An adapter translates both ways, so a second provider
  is a new adapter and nothing else.
- **`Result` is not `Response`.** A `Response` is one model call, for the
  loop; a `Result` is the whole question, for the app. The app never sees
  `:tool_use`, and `:turn_limit` comes from the loop, not the model.
- **Optional provider dependency.** The gemspec depends only on
  storytelling, which depends on nothing. The Anthropic adapter calls
  `require "anthropic"` only when it is built, and says which gem to add if
  it is missing. Rails' ActiveStorage does the same with cloud SDKs.
- **Inheritance for tools, reflection for discovery.** Tools subclass an
  abstract `Tool`; `Toolbox.from_namespace(Tools)` offers every subclass in
  a module, so adding a tool is adding a file. The trade-off: every class in
  that module reaches the model, and each must be built with no arguments.
- **Convention over configuration.** The tools live in a top-level `Tools`
  module, so there is nothing to configure.
- **Fail at boot, not on the first question.** A missing key, gem or
  setting raises in `TinyAgent.configure`, when the app starts.
- **A new `Run` per question.** State of one question (history, call
  count) lives in the run. The agent only holds the configuration and
  builds runs with it, so by default it can serve many questions, even at
  the same time.
- **A conversation is a setting, not a class.** `keep: true` makes
  the agent hand each `Run` the earlier messages and keep the new ones. The
  trade-off: such an agent holds state, so it is one per chat, not one per
  app. It keeps a question only when it ends `:ok`, so the history never
  ends with tool calls that have no results, which the API would reject.
- **The record is data, the story is words.** Behind each story, a hidden
  record holds the raw facts and converts to a hash; the texts only read
  it. A web page or a different format would be another reader of it.
- **Storytelling is its own gem.** Telling, listening and recording know
  nothing about agents, so they left. What stays is the agent's vocabulary,
  in one script: `Storytelling.tell` names the methods and gives a block
  or lambda per step and per status. The blocks are kept on the script
  and run with `instance_exec` when the story is read, like
  `before_action` in Rails; the wrapping is `Module#prepend` from outside.
- **Narrate is publish and listen.** The code that asks does not know it is
  heard, as with `ActiveSupport::Notifications`: each run publishes when
  its story ends, a block listens. The loop holds the work only; the
  script says which method is the story and which are its steps, and
  storytelling does the timing, recording and publishing. Fiber storage, not a
  global, holds the listeners, so concurrent requests do not hear each
  other.
- **Recorders are duck-typed, both ways.** Anything with `record(told)`
  works as a recorder: a class, an object, an Active Record model. And the
  three in `Storytelling` ask little of what they record: `story` and
  `ok?` for the log, `to_h` for the file. That is why they could move out
  of tiny_agent: an agent's question is just one subject they can keep.
- **Watching never breaks answering.** A recorder that raises only warns.
  A question that raises is still recorded, then raises again.
- **No price table.** Prices change and differ by model and contract, so
  they come from the app's configuration.
- **A clock you can replace.** `Run` takes a `clock:` with `call` (now)
  and `sleep(seconds)`, `TinyAgent::Clock` by default, so tests use a fake
  clock: exact durations, and a retry's pause that waits for nothing.
- **Testable without the network.** `FakeLLM` is a scripted adapter; every
  test of the loop runs against it.

## How it was built

In two parts, and the difference matters if you are judging the code or
its author:

- **By hand, as lessons.** The first version was one 119-line file that I
  typed line by line to learn the loop. It is not in this repository's
  history, which starts after it. It did this: call the
  model, loop while `stop_reason` is `tool_use`, answer every tool call,
  cap a question at 6 model calls, turn tool failures into error results.
- **With an AI coding agent.** Everything in this history was written
  with Claude Code on 4 December 2026, with me directing: the split into
  files, the provider adapter, configuration, the Rails pieces, the tool
  generator, the telling, the tests and this README. The commit history
  shows that pace.

No application uses it in production, and neither gem is on RubyGems.

## Running the tests

The Gemfile reads storytelling from a clone beside this one, so get both:

```
git clone https://github.com/offjeff91/storytelling
git clone https://github.com/offjeff91/tiny-agent
cd tiny-agent
bundle install
bundle exec rake test        # both suites
bundle exec rake test:lib    # the gem
bundle exec rake test:rails  # the generator and the Railtie
bundle exec standardrb .     # style
```

The two suites run in separate processes because loading Rails adds
methods to core classes, which could hide a bug in the gem. The
storytelling gem has its own tests, in its repository. No test calls a
real API: the loop is tested against `FakeLLM` (`test/fake_llm.rb`), and the
Anthropic adapter against `FakeClient` (`test/fake_client.rb`), which stands
in for the SDK's client. `bin/console` opens IRB with the gem loaded.

## Exercises

Ways to learn more by changing the code:

1. Write an OpenAI adapter in `lib/tiny_agent/providers/`. Only the adapter
   and the factory should change.
2. Add a `max_cost` limit next to `max_calls`.
3. Ask for confirmation before running a tool marked as dangerous.
4. Stream the answer: what would `Run` and the adapter need to share?
5. Write an Active Record recorder and a page that lists the stories of
   the last day's questions, with their total cost.
6. Stream the steps as they happen: let a recorder see each step, not only
   the finished story. What would the record behind it need?
7. Keep a conversation across HTTP requests in Rails. `messages` holds
   `ToolCall` and `ToolResult` objects: how would you store and rebuild them?
8. Retry at the question level: when a question ends `:provider_error` and
   `result.retryable?`, ask it again later, in a job, with a backoff. The
   loop never does this itself; only `BusyRetry` asks again, within one
   question's deadline.

## Requirements

Ruby 3.2 or newer. The Anthropic provider is tested with the `anthropic`
gem 2.17, and the generator and the Railtie with Rails 8.1.
