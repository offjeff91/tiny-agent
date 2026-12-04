module TinyAgent
  # Loaded only inside a Rails app (see lib/tiny_agent.rb). It reads
  # config/tiny_agent.yml for the current environment and passes it to
  # TinyAgent.configure, so the app needs no initializer. It also loads the
  # tools module: Zeitwerk loads a class only on first use, and
  # Toolbox.from_namespace finds only classes that are already loaded.
  class Railtie < Rails::Railtie
    # to_prepare runs at boot and again after each code reload in development.
    config.to_prepare { Railtie.setup(Rails.application) }

    def self.setup(app)
      return unless app.root.join("config", "tiny_agent.yml").exist?

      settings = app.config_for(:tiny_agent)
      TinyAgent.configure(**settings)
      return if settings[:tools].nil?

      app.autoloaders.main.eager_load_namespace(Object.const_get(settings[:tools]))
    end
  end
end
