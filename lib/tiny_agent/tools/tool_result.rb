module TinyAgent
  ToolResult = Data.define(:tool_call_id, :content, :error) do
    def initialize(tool_call_id:, content:, error: false)
      super
    end

    # The note tells the model it is partial; scrub drops a character cut in half.
    def capped(max_bytes)
      return self if content.bytesize <= max_bytes
      kept = content.byteslice(0, max_bytes).scrub("")
      with(content: "#{kept}\n[cut: showing the first #{max_bytes} of #{content.bytesize} bytes]")
    end
  end
end
