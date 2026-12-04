module TinyAgent
  class NotConfigured < StandardError; end

  # By convention the app's tools live in a top-level Tools module: every
  # TinyAgent::Tool subclass in it is offered to the model. An app without
  # that module gets an agent with no tools.
  TOOLS_MODULE = :Tools

  # Set once, at boot, with the app's settings:
  #
  #   TinyAgent.configure(provider: "anthropic", model: "claude-sonnet-5-5",
  #     max_tokens: 16_000, api_key: ENV["ANTHROPIC_API_KEY"], max_calls: 6)
  #
  # provider picks the adapter; every key the gem does not know (model,
  # max_tokens, api_key) goes to that adapter, which rejects the ones it
  # does not take. Instead of provider, llm: takes an adapter already built,
  # such as a fake one in tests; provider settings next to it would be
  # ignored, so they raise instead.
  #
  # The rest says what to do with the trace of each question, with keys
  # that fit in a YAML file:
  #   pricing          {input_per_million:, output_per_million:}, to show costs
  #   log              true to write each question's story to logger
  #   logger           where log writes; $stdout by default, Rails.logger in Rails
  #   traces           a file to save every trace in, one JSON line each
  #   keep_traces_for  days to keep saved traces; without it, they are all kept
  #   recorders        more recorders, any objects with record(trace)
  #
  # The recorders are Storytelling's (Storytelling::Recorders).
  def self.configure(provider: nil, llm: nil, max_calls: 6, pricing: nil, log: false, logger: nil,
    traces: nil, keep_traces_for: nil, recorders: [], **provider_options)
    if llm
      ignored = provider_options.keys
      ignored.unshift(:provider) if provider
      raise ArgumentError, "llm: replaces the provider settings; remove #{ignored.join(", ")}" if ignored.any?
    end
    raise ArgumentError, "keep_traces_for: needs traces: to know which file to clean" if keep_traces_for && !traces

    @llm = llm || Providers.build(provider, **provider_options)
    @max_calls = max_calls
    @pricing = pricing && Trace::Pricing.new(**pricing)
    @recorders = recorders.dup
    @recorders << Storytelling::Recorders::Log.new(logger || Logger.new($stdout), tag: "tiny_agent") if log
    @recorders << Storytelling::Recorders::JsonLines.new(traces, keep_for: keep_traces_for, load: Trace.method(:from_h)) if traces
  end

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
    Agent.new(llm: @llm, toolbox:, max_calls: @max_calls, keep:, pricing: @pricing, recorders: @recorders)
  end

  def self.toolbox
    tools = tools_module
    tools ? Toolbox.from_namespace(tools) : Toolbox.new([])
  end
  private_class_method :toolbox
end
