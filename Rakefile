require "rake/testtask"

# The gem's tests and the Rails tests (generator, railtie) run in separate
# processes: the Rails tests load Rails, whose core extensions could hide a
# gem bug.

Rake::TestTask.new("test:lib") do |t|
  t.libs << "lib" << "test"
  t.test_files = FileList["test/**/*_test.rb"].exclude("test/rails/**/*")
  t.warning = false # the anthropic gem's dependencies print warnings under -w
end

Rake::TestTask.new("test:rails") do |t|
  t.libs << "lib" << "test"
  t.test_files = FileList["test/rails/**/*_test.rb"]
  t.warning = false # so does Rails
end

desc "Run the gem's tests and the Rails tests"
task test: ["test:lib", "test:rails"]

task default: :test
