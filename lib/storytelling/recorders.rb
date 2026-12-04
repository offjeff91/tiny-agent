module Storytelling
  # Where finished subjects go: a recorder is any object with
  # record(subject). Three come with storytelling:
  #
  #   Memory     keeps the last ones in memory, for the console and tests
  #   Log        writes each one's story to a Logger: the verbose mode
  #   JsonLines  saves them to a file, deleting the ones older than keep_for days
  #
  # Each needs a little of the subject: Log its story (and ok?, if it has
  # one), JsonLines its to_h. To keep them elsewhere, such as a database
  # table, write a class with record(subject).
  module Recorders
    # Hands subject to every recorder. One that raises does not stop the
    # others, nor the caller: watching must never break the work watched.
    def self.record(subject, to:)
      to.each do |recorder|
        recorder.record(subject)
      rescue => e
        warn "storytelling: #{recorder.class} could not record a #{subject.class}: #{e.class}: #{e.message}"
      end
      nil
    end
  end
end
