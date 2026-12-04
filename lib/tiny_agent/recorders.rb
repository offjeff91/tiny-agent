module TinyAgent
  # Where finished traces go. A recorder is any object with record(trace);
  # the agent calls every configured recorder once per ask, when the
  # question ends, also when it ends in an error. The gem has three:
  #
  #   Memory     keeps the last traces in memory, for the console and tests
  #   Log        writes each trace's story to a Logger: the verbose mode
  #   JsonLines  saves traces to a file, deleting the ones older than keep_for days
  #
  # A recorder that raises does not break the question: the agent warns
  # and goes on. To keep traces elsewhere (a database table, a log service),
  # write a class with record(trace) and pass it in recorders:.
  module Recorders
  end
end
