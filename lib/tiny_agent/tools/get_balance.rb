module TinyAgent
  module Tools
    class GetBalance < Tool
      def name
        "get_balance"
      end

      def description
        "Total of the user's expenses."
      end

      def input_schema
        {type: "object", properties: {}}
      end

      def call(_input)
        1032.40 # hard-coded for now
      end
    end
  end
end
