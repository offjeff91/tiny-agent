require "test_helper"

class ProviderFailureTest < Minitest::Test
  # Stands in for Run, under the module: asking the model raises error.
  Below = Module.new do
    private

    def ask_model = error ? raise(error) : :answered

    def stop(status, **fields) = throw(:stop, [status, fields])
  end

  Host = Struct.new(:error) do
    include Below
    include TinyAgent::Agent::Run::ProviderFailure

    def ask_model! = catch(:stop) { ask_model }
  end

  def test_asks_the_model_when_nothing_fails
    assert_equal :answered, Host.new(nil).ask_model!
  end

  def test_a_provider_error_stops_with_its_kind
    assert_equal [:provider_error, {failure: :busy}], Host.new(TinyAgent::Providers::Busy.new).ask_model!
  end

  def test_a_timeout_stops_at_the_deadline
    assert_equal [:timed_out, {}], Host.new(TinyAgent::Providers::Timeout.new("Request timed out.")).ask_model!
  end

  def test_any_other_error_is_raised
    assert_raises(KeyError) { Host.new(KeyError.new("missing")).ask_model! }
  end
end
