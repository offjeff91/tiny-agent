module TinyAgent
  class NotConfigured < StandardError; end

  # By convention the app's tools live in a top-level Tools module: every
  # TinyAgent::Tool subclass in it is offered to the model. An app without
  # that module gets an agent with no tools.
  TOOLS_MODULE = :Tools

  # Set once, at boot, with the app's settings:
  #
  #   TinyAgent.configure(provider: "anthropic", model: "claude-sonnet-5-5",
  #     max_tokens: 16_000, api_key: ENV["ANTHROPIC_API_KEY"], max_calls: 6, deadline: 75,
  #     pricing: {input_tokens: 3.0, output_tokens: 15.0})
  #
  # provider picks the adapter; every key the gem does not know (model,
  # max_tokens, api_key) goes to that adapter, which rejects the ones it
  # does not take. Instead of provider, llm: takes an adapter already built,
  # such as a fake one in tests; provider settings next to it would be
  # ignored, so they raise instead.
  #
  # deadline: is the seconds one question may take in all, 75 by default.
  #
  # pricing: is what the provider charges, in dollars per million input and
  # output tokens; Usage#cost reads it. How each question is told and saved
  # is not set here: see Storytelling.configure(TinyAgent, ...), after
  # requiring lib/tiny_agent/storytelling.rb.
  def self.configure(provider: nil, llm: nil, max_calls: 6, deadline: 75, pricing: nil, **provider_options)
    if llm
      ignored = provider_options.keys
      ignored.unshift(:provider) if provider
      raise ArgumentError, "llm: replaces the provider settings; remove #{ignored.join(", ")}" if ignored.any?
    end

    @llm = llm || Providers.build(provider, **provider_options)
    @max_calls = max_calls
    @deadline = deadline
    @pricing = pricing
  end

  # The prices given to configure, or nil.
  def self.pricing = @pricing

  # The Tools module, or nil when the app has none.
  def self.tools_module
    Object.const_get(TOOLS_MODULE) if Object.const_defined?(TOOLS_MODULE)
  end

  # An Agent with the configured adapter and the app's tools. The adapter
  # is shared: it holds only settings and an HTTP client. The toolbox is
  # built on each call, so in development a reloaded tool is seen.
  # keep: true gives a chat session, whose questions share a history.
  def self.agent(keep: false)
    raise NotConfigured, "call TinyAgent.configure first" if @llm.nil?
    Agent.new(llm: @llm, toolbox:, max_calls: @max_calls, deadline: @deadline, keep:)
  end

  def self.toolbox
    tools = tools_module
    tools ? Toolbox.from_namespace(tools) : Toolbox.new([])
  end
  private_class_method :toolbox
end
