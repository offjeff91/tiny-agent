module TinyAgent
  module Tools
    class FindCategory < Tool
      IDS = {"groceries" => 7, "rent" => 3}

      def name
        "find_category"
      end

      def description
        "Find the id of an expense category by its name."
      end

      def input_schema
        {type: "object", properties: {name: {type: "string"}}, required: ["name"]}
      end

      def call(input)
        IDS.fetch(input[:name].downcase, "not found")
      end
    end
  end
end
