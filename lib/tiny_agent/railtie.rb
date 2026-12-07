module TinyAgent
  # Configures the gem from config/tiny_agent.yml, so the app needs no
  # initializer, and loads app/models/tools, which Zeitwerk would load only
  # on first use. A telling: section goes to Storytelling.configure.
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
      ::Storytelling.configure(TinyAgent, logger: Rails.logger, **telling)
    end
  end
end
