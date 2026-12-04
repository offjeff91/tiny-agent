# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# The sibling repository, until storytelling is published.
gem "storytelling", path: "../storytelling"

group :development do
  # Optional at runtime: apps that use provider "anthropic" add it themselves.
  gem "anthropic", "~> 2.17"
  gem "minitest", "~> 5.25"
  # Only to test the tiny_agent:tool generator; apps bring their own Rails.
  gem "railties", "~> 8.1"
  gem "rake", "~> 13.2"
  gem "standard", "~> 1.57"
end
