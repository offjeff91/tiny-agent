module TinyAgent
  module Storytelling
    # Tells anything done in steps in plain English: some header lines, a
    # blank line, then one numbered line per step. The subject only needs a
    # steps method. A subclass declares the lines:
    #
    #   class OrderStory < Storytelling::Story
    #     header { "Order #{subject.number}" }
    #     step(Paid) { |paid| "Paid #{paid.amount}." }
    #     step(Shipped) { |shipped| "Shipped with #{shipped.carrier}." }
    #   end
    #
    #   OrderStory.new(order).to_s
    #
    # Each block runs inside the story (instance_exec), so it can call
    # subject, the Format methods and the subclass's private methods.
    # The declarations belong to the class that makes them: a subclass of
    # OrderStory would start with none.
    class Story
      include Format

      class << self
        # A line of the header, in the order declared.
        def header(&block)
          headers << block
        end

        # How to tell a step of this class.
        def step(type, &block)
          step_lines[type] = block
        end

        def headers
          @headers ||= []
        end

        def step_lines
          @step_lines ||= {}
        end
      end

      def initialize(subject)
        @subject = subject
      end

      def to_s
        lines = self.class.headers.map { |header| instance_exec(&header) }
        lines << ""
        lines.concat(subject.steps.each_with_index.map { |step, index| "#{index + 1}. #{step_line(step)}" })
        lines.join("\n")
      end

      private

      attr_reader :subject

      def step_line(step)
        line = self.class.step_lines.fetch(step.class) { raise ArgumentError, "#{self.class} does not know how to tell a #{step.class}" }
        instance_exec(step, &line)
      end
    end
  end
end
