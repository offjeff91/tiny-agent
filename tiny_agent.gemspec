require_relative "lib/tiny_agent/version"

Gem::Specification.new do |spec|
  spec.name = "tiny_agent"
  spec.version = TinyAgent::VERSION
  spec.summary = "A small LLM agent loop with tools, written to be read."
  spec.authors = ["Jefferson Fernandes"]
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.rb", "lib/**/*.tt", "lib/**/*.yml"]
  spec.require_paths = ["lib"]

  # Tells, listens to and records what each question did.
  spec.add_dependency "storytelling", "~> 0.10"
end
