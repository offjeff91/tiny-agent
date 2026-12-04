require "rake/testtask"

# Three suites, each in its own process. The Rails tests (generator,
# railtie) load Rails, whose core extensions could hide a gem bug. The
# storytelling tests load only storytelling, which proves it works without
# tiny_agent.
Rake::TestTask.new("test:storytelling") do |t|
  t.libs << "lib"
  t.test_files = FileList["test/storytelling/**/*_test.rb"]
end

Rake::TestTask.new("test:lib") do |t|
  t.libs << "lib" << "test"
  t.test_files = FileList["test/**/*_test.rb"].exclude("test/rails/**/*", "test/storytelling/**/*")
  t.warning = false # the anthropic gem's dependencies print warnings under -w
end

Rake::TestTask.new("test:rails") do |t|
  t.libs << "lib" << "test"
  t.test_files = FileList["test/rails/**/*_test.rb"]
  t.warning = false # so does Rails
end

desc "Run the storytelling, gem and Rails tests"
task test: ["test:storytelling", "test:lib", "test:rails"]

task default: :test
