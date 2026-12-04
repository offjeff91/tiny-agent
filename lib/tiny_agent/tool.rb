module TinyAgent
  Tool = Struct.new(:name, :description, :input_schema, :handler) do
    def definition
      {name: name, description: description, input_schema: input_schema}
    end
  end
end
