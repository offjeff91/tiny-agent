module TinyAgent
  # Example tools with fixed values, used when Agent.new gets no toolbox.
  CATEGORY_IDS = {"groceries" => 7, "rent" => 3}
  CATEGORY_TOTALS = {7 => 132.40, 3 => 900.00}

  DEFAULT_TOOLBOX = Toolbox.new([
    Tool.new(
      name: "get_balance",
      description: "Total of the user's expenses.",
      input_schema: {type: "object", properties: {}},
      handler: ->(_input) { 1032.40 } # hard-coded for now
    ),
    Tool.new(
      name: "find_category",
      description: "Find the id of an expense category by its name.",
      input_schema: {type: "object", properties: {name: {type: "string"}}, required: ["name"]},
      handler: ->(input) { CATEGORY_IDS.fetch(input[:name].downcase, "not found") }
    ),
    Tool.new(
      name: "get_category_total",
      description: "Total spent in one category, given the category id.",
      input_schema: {type: "object", properties: {category_id: {type: "integer"}}, required: ["category_id"]},
      handler: ->(input) { CATEGORY_TOTALS.fetch(input[:category_id], "not found") }
    )
  ])
end
