module TinyAgent
  # Example tools with fixed values, used when Agent.new gets no toolbox.
  DEFAULT_TOOLBOX = Toolbox.new([
    Tools::GetBalance.new,
    Tools::FindCategory.new,
    Tools::GetCategoryTotal.new
  ])
end
