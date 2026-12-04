module TinyAgent
  # Loaded only inside a Rails app (see lib/tiny_agent.rb). It reads
  # config/tiny_agent.yml for the current environment and passes it to
  # TinyAgent.configure, so the app needs no initializer. It also loads the
  # Tools module (app/models/tools/): Zeitwerk loads a class only on first
  # use, and Toolbox.from_namespace finds only classes already loaded.
  #
  # A telling: section, when there is one, loads the storytelling script
  # (lib/tiny_agent/storytelling.rb) and goes to Storytelling.configure for
  # TinyAgent::Trace. There log: true writes to Rails.logger, and a file:
  # is relative to the app's root, so
  # "log/tiny_agent.jsonl" lands in the app's log folder. recorders: lists
  # class names, since YAML cannot hold objects; each class must answer
  # record(trace) itself, like an Active Record model.
  class Railtie < Rails::Railtie
    # to_prepare runs at boot and again after each code reload in development.
    config.to_prepare { Railtie.setup(Rails.application) }

    def self.setup(app)
      return unless app.root.join("config", "tiny_agent.yml").exist?

      settings = app.config_for(:tiny_agent).to_h
      telling = settings.delete(:telling)
      TinyAgent.configure(**settings)
      tell(app, telling.to_h) if telling
      tools = TinyAgent.tools_module
      app.autoloaders.main.eager_load_namespace(tools) if tools
    end

    def self.tell(app, telling)
      require "tiny_agent/storytelling"
      telling[:file] = app.root.join(telling[:file]).to_s if telling[:file]
      telling[:recorders] = telling[:recorders].map { |name| Object.const_get(name) } if telling[:recorders]
      ::Storytelling.configure(Trace, logger: Rails.logger, **telling)
    end
  end
end
