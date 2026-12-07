module TinyAgent
  # The answer to one ToolCall. error is true when the tool failed or does not exist.
  ToolResult = Data.define(:tool_call_id, :content, :error) do
    def initialize(tool_call_id:, content:, error: false)
      super
    end

    # A copy whose content has at most max_bytes bytes, followed by a note
    # that it was cut, so the model knows it is partial. A result that
    # already fits is returned as it is. scrub drops a character the cut
    # split in half.
    def capped(max_bytes)
      return self if content.bytesize <= max_bytes
      kept = content.byteslice(0, max_bytes).scrub("")
      with(content: "#{kept}\n[cut: showing the first #{max_bytes} of #{content.bytesize} bytes]")
    end
  end
end
