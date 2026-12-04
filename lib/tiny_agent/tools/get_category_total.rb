module TinyAgent
  module Tools
    class GetCategoryTotal < Tool
      TOTALS = {7 => 132.40, 3 => 900.00}

      def name
        "get_category_total"
      end

      def description
        "Total spent in one category, given the category id."
      end

      def input_schema
        {type: "object", properties: {category_id: {type: "integer"}}, required: ["category_id"]}
      end

      def call(input)
        TOTALS.fetch(input[:category_id], "not found")
      end
    end
  end
end
