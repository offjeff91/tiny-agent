require "rake/testtask"

# The gem's tests and the generator tests run in separate processes: the
# generator tests load Rails, whose core extensions could hide a gem bug.
Rake::TestTask.new("test:lib") do |t|
  t.libs << "lib" << "test"
  t.test_files = FileList["test/**/*_test.rb"].exclude("test/generators/**/*")
  t.warning = false # the anthropic gem's dependencies print warnings under -w
end

Rake::TestTask.new("test:generators") do |t|
  t.libs << "lib" << "test"
  t.test_files = FileList["test/generators/**/*_test.rb"]
  t.warning = false # so does Rails
end

desc "Run the gem's tests and the generator tests"
task test: ["test:lib", "test:generators"]

task default: :test
