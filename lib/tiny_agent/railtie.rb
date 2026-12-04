module TinyAgent
  # Loaded only inside a Rails app (see lib/tiny_agent.rb). It reads
  # config/tiny_agent.yml for the current environment and passes it to
  # TinyAgent.configure, so the app needs no initializer. It also loads the
  # Tools module (app/models/tools/): Zeitwerk loads a class only on first
  # use, and Toolbox.from_namespace finds only classes already loaded.
  #
  # log: true writes to Rails.logger, and a traces: file is relative to the
  # app's root, so "log/tiny_agent.jsonl" lands in the app's log folder.
  # recorders: lists class names, since YAML cannot hold objects; each
  # class must answer record(trace) itself, like an Active Record model.
  class Railtie < Rails::Railtie
    # to_prepare runs at boot and again after each code reload in development.
    config.to_prepare { Railtie.setup(Rails.application) }

    def self.setup(app)
      return unless app.root.join("config", "tiny_agent.yml").exist?

      settings = app.config_for(:tiny_agent).to_h
      settings[:traces] = app.root.join(settings[:traces]).to_s if settings[:traces]
      settings[:recorders] = settings[:recorders].map { |name| Object.const_get(name) } if settings[:recorders]
      TinyAgent.configure(logger: Rails.logger, **settings)
      tools = TinyAgent.tools_module
      app.autoloaders.main.eager_load_namespace(tools) if tools
    end
  end
end
