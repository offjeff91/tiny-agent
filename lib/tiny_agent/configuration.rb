module TinyAgent
  class NotConfigured < StandardError; end

  # Every Tool subclass in the app's top-level Tools module is offered to the model.
  TOOLS_MODULE = :Tools

  # Once, at boot. Keys the gem does not know go to the adapter, which
  # rejects a typo. llm: is an adapter already built, for tests. proposals:
  # is where proposals wait for confirmation (see Proposals).
  def self.configure(provider: nil, llm: nil, max_calls: 6, deadline: 75, max_result_bytes: 12_000, pricing: nil, proposals: Proposals::Memory.new, **provider_options)
    if llm
      ignored = provider_options.keys
      ignored.unshift(:provider) if provider
      raise ArgumentError, "llm: replaces the provider settings; remove #{ignored.join(", ")}" if ignored.any?
    end

    @llm = llm || Providers.build(provider, **provider_options)
    @limits = {max_calls:, deadline:, max_result_bytes:}
    @pricing = pricing
    @proposals = proposals
  end

  def self.pricing = @pricing

  def self.tools_module
    Object.const_get(TOOLS_MODULE) if Object.const_defined?(TOOLS_MODULE)
  end

  # A new agent each time, so in development a reloaded tool is seen.
  def self.agent(keep: false)
    raise NotConfigured, "call TinyAgent.configure first" if @llm.nil?
    Agent.new(llm: @llm, toolbox:, keep:, proposals: @proposals, **@limits)
  end

  def self.toolbox
    tools = tools_module
    tools ? Toolbox.from_namespace(tools) : Toolbox.new([])
  end
  private_class_method :toolbox
end
