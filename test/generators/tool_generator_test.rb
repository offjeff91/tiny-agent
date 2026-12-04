require "minitest/autorun"
require "rails/generators"
require "rails/generators/test_case"
require "generators/tiny_agent/tool/tool_generator"

class ToolGeneratorTest < Rails::Generators::TestCase
  # The real generator, answering the terminal questions from a script.
  class ScriptedToolGenerator < TinyAgent::Generators::ToolGenerator
    source_root TinyAgent::Generators::ToolGenerator.source_root

    # Class-level only: Thor runs every public instance method as a step.
    cattr_accessor :answers, default: [], instance_accessor: false

    private

    def interactive?
      true
    end

    def ask(_statement, *_args)
      self.class.answers.shift
    end

    def yes?(_statement, *_args)
      self.class.answers.shift == "y"
    end
  end

  tests TinyAgent::Generators::ToolGenerator
  destination File.expand_path("../../tmp/generators", __dir__)
  setup :prepare_destination

  def test_options_fill_name_description_and_schema
    run_generator %w[get_category_total --description Total\ spent\ in\ one\ category. --params category_id:integer:required note:string]

    assert_file "app/models/tools/get_category_total.rb" do |source|
      assert_match "module Tools", source
      assert_match "class GetCategoryTotal < TinyAgent::Tool", source
      assert_match %("get_category_total"), source
      assert_match %("Total spent in one category."), source
      assert_match %({type: "object", properties: {category_id: {type: "integer"}, note: {type: "string"}}, required: ["category_id"]}), source
      assert_match "input is a hash with symbol keys: :category_id, :note.", source
      assert_match %(raise "get_category_total is not implemented yet"), source
    end
    assert_file "test/models/tools/get_category_total_test.rb", /class Tools::GetCategoryTotalTest < ActiveSupport::TestCase/
  end

  def test_without_a_terminal_it_uses_placeholders_and_no_parameters
    run_generator %w[get_balance]

    assert_file "app/models/tools/get_balance.rb" do |source|
      assert_match %("TODO: describe what get_balance does."), source
      assert_match %({type: "object", properties: {}}), source
      assert_match "input is an empty hash", source
    end
  end

  def test_asks_in_the_terminal_for_what_options_did_not_give
    self.generator_class = ScriptedToolGenerator
    ScriptedToolGenerator.answers = ["Find a category id by name.", "y", "name", "string", "Category name, like rent", "y", "n"]

    run_generator %w[find_category]

    assert_file "app/models/tools/find_category.rb" do |source|
      assert_match %("Find a category id by name."), source
      assert_match %({type: "object", properties: {name: {type: "string", description: "Category name, like rent"}}, required: ["name"]}), source
    end
  end

  def test_params_take_a_description_after_the_required_flag
    run_generator ["get_category_total", "--description", "Total.", "--params",
      "category_id:integer:required:Id from find_category: a number", "note:string::Free text", "limit:integer"]

    assert_file "app/models/tools/get_category_total.rb" do |source|
      assert_match %({type: "object", properties: {) +
        %(category_id: {type: "integer", description: "Id from find_category: a number"}, ) +
        %(note: {type: "string", description: "Free text"}, ) +
        %(limit: {type: "integer"}}, required: ["category_id"]}), source
    end
  end

  def test_an_empty_parameter_description_in_the_terminal_leaves_it_out
    self.generator_class = ScriptedToolGenerator
    ScriptedToolGenerator.answers = ["Balance.", "y", "currency", "string", "", "n", "n"]

    run_generator %w[get_balance]

    assert_file "app/models/tools/get_balance.rb", /properties: \{currency: \{type: "string"\}\}\}/
  end

  def test_rejects_a_third_part_other_than_required
    errors = capture(:stderr) { run_generator %w[get_balance --description Balance. --params id:integer:requird] }

    assert_match(/must be required or empty, not "requird"/, errors)
    assert_no_file "app/models/tools/get_balance.rb"
  end

  def test_an_empty_or_missing_answer_gives_the_placeholder_description
    self.generator_class = ScriptedToolGenerator
    ScriptedToolGenerator.answers = [nil, "n"]

    run_generator %w[get_balance]

    assert_file "app/models/tools/get_balance.rb", /"TODO: describe what get_balance does."/
  end

  def test_module_option_changes_the_module_and_the_path
    run_generator %w[get_balance --module Agents::Tools --description Balance.]

    assert_file "app/models/agents/tools/get_balance.rb", /module Agents::Tools/
    assert_file "test/models/agents/tools/get_balance_test.rb", /class Agents::Tools::GetBalanceTest/
  end

  def test_rejects_an_unknown_type
    # Thor prints a Thor::Error to stderr and stops before creating files.
    errors = capture(:stderr) { run_generator %w[get_balance --description Balance. --params id:float] }

    assert_match(/unknown type "float"/, errors)
    assert_no_file "app/models/tools/get_balance.rb"
  end

  def test_rejects_a_parameter_name_that_is_not_snake_case
    errors = capture(:stderr) { run_generator %w[get_balance --description Balance. --params categoryId:integer] }

    assert_match(/must be snake_case/, errors)
    assert_no_file "app/models/tools/get_balance.rb"
  end
end
