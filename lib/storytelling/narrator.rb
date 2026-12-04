module Storytelling
  # For code that does its work in steps and keeps a record of it: the
  # subject of its story. narrate wraps that work and takes care of the
  # telling, so the work itself has none of it:
  #
  #   class Checkout
  #     include Storytelling::Narrator
  #
  #     def call
  #       narrate(record) do
  #         pay
  #         ship
  #         :shipped
  #       end
  #     end
  #   end
  #
  # When the block returns, the subject hears finished(value, at:); when it
  # raises, failed(error, at:), and the error goes on. Either way, the
  # subject is then published for whoever listens (Storytelling.listen).
  #
  # The block must end by returning its value. A return or break inside it
  # would leave without telling the subject how it ended, so narrate raises
  # Unfinished instead of letting that pass in silence.
  module Narrator
    class Unfinished < StandardError; end

    private

    # clock is anything with call returning the current Time; tests pass a fake one.
    def narrate(subject, clock: -> { Time.now })
      told = false
      value = yield
      subject.finished(value, at: clock.call)
      told = true
      value
    rescue => e
      told = true
      subject.failed(e, at: clock.call)
      raise
    ensure
      raise Unfinished, "the block left with return or break; end it with its value" unless told
      Storytelling.publish(subject)
    end
  end
end
