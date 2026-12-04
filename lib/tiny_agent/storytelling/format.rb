module TinyAgent
  # The parts of telling a story that know nothing about agents, kept apart
  # so they could leave for a gem of their own. Nothing in Storytelling may
  # use TinyAgent outside this namespace.
  module Storytelling
    # How numbers, times and texts read in a story. Include it to call these
    # as private methods, or call them on the module: Format.seconds(0.5).
    module Format
      MAX_TEXT = 200

      module_function

      # Text in double quotes, cut to MAX_TEXT characters.
      def quote(text)
        %("#{cut(text)}")
      end

      def cut(text, max = MAX_TEXT)
        (text.length > max) ? "#{text[0, max]}..." : text
      end

      # Milliseconds under a second, seconds with one decimal from there.
      def seconds(value)
        (value < 1) ? "#{(value * 1000).round} ms" : format("%.1f s", value)
      end

      # An integer with commas: 1335 reads 1,335.
      def number(value)
        value.to_s.reverse.scan(/\d{1,3}/).join(",").reverse
      end

      def plural(count, word)
        "#{count} #{word}#{"s" unless count == 1}"
      end
    end
  end
end
