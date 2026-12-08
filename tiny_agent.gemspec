require_relative "lib/tiny_agent/version"

Gem::Specification.new do |spec|
  spec.name = "tiny_agent"
  spec.version = TinyAgent::VERSION
  spec.summary = "A small LLM agent loop with tools, written to be read."
  spec.description = "A small LLM agent loop in plain Ruby: it calls the model, runs the tools it asks for and answers, with limits, proposals for writes and a story of what each question did. Meant for learning how an agent works inside, not for production."
  spec.authors = ["Jefferson Fernandes"]
  spec.homepage = "https://github.com/offjeff91/tiny-agent"
  spec.metadata["source_code_uri"] = spec.homepage
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.{rb,tt,yml}", "README.md"]
  spec.require_paths = ["lib"]

  # Tells, listens to and records what each question did.
  spec.add_dependency "storytelling", "~> 0.1"
end
