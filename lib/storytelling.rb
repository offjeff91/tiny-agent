require_relative "storytelling/format"
require_relative "storytelling/story"
require_relative "storytelling/narrator"
require_relative "storytelling/recorders"
require_relative "storytelling/recorders/memory"
require_relative "storytelling/recorders/log"
require_relative "storytelling/recorders/json_lines"

# Telling, in plain English, what was done in steps. It knows nothing about
# tiny_agent, which uses it, so it can become a gem of its own.
#
# Format reads numbers, times and texts; Story is the base for a story of
# any subject with steps; Narrator wraps the work a story is about;
# Recorders keep finished subjects. And below: code that did something worth telling
# publishes it, and code that wants to know listens for the length of a block.
#
#   heard = Storytelling.listen { checkout(order) }
#   heard # => everything published while checkout ran
#
# The code inside the block does not know it is heard. The listeners live
# in fiber storage, so each request or thread hears only its own work, and
# a thread or fiber started inside the block is heard too: it inherits
# that storage. Blocks may nest; each one hears what is published inside.
module Storytelling
  LISTENERS = :storytelling_listeners

  # Runs the block and returns what was published while it ran, in order.
  def self.listen
    heard = []
    outer = Fiber[LISTENERS] || []
    Fiber[LISTENERS] = outer + [heard]
    yield
    heard
  ensure
    Fiber[LISTENERS] = outer
  end

  # Hands subject to every block listening now; with none, does nothing.
  def self.publish(subject)
    (Fiber[LISTENERS] || []).each { |heard| heard << subject }
    nil
  end
end
