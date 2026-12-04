module TinyAgent
  class NotConfigured < StandardError; end

  # Set once, at boot, with the app's settings:
  #
  #   TinyAgent.configure(provider: "anthropic", model: "claude-sonnet-5-5",
  #     max_tokens: 16_000, api_key: "...", max_calls: 6, tools: "Tools")
  #
  # provider picks the adapter; every key the gem does not know (model,
  # max_tokens, api_key) goes to that adapter, which rejects the ones it
  # does not take. Instead of provider, llm: takes an adapter already built,
  # such as a fake one in tests. tools names the module whose Tool classes
  # the agent gets.
  def self.configure(provider: nil, llm: nil, max_calls: 6, tools: nil, **provider_options)
    @llm = llm || Providers.build(provider, **provider_options)
    @max_calls = max_calls
    @tools = tools
  end

  # A new Agent for each question, since an agent keeps its last ask. The
  # adapter is shared: it holds only settings and an HTTP client.
  def self.agent
    raise NotConfigured, "call TinyAgent.configure first" if @llm.nil?
    Agent.new(llm: @llm, toolbox:, max_calls: @max_calls)
  end

  # The tools module is looked up on each call, so a reloaded module is seen.
  def self.toolbox
    return Toolbox.new([]) if @tools.nil?
    namespace = @tools.is_a?(Module) ? @tools : Object.const_get(@tools)
    Toolbox.from_namespace(namespace)
  end
  private_class_method :toolbox
end
