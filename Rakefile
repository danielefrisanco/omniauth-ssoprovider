# frozen_string_literal: true

require "bundler/gem_tasks"
require "rake/testtask"
require "rspec/core/rake_task"

# --- Testing Tasks ---

# Define the RSpec task
RSpec::Core::RakeTask.new(:spec)

# Define the default task to run tests
task default: :spec

# --- Build and Install Tasks ---

# Rake task to install the gem locally (for testing the packaging)
desc "Install the gem locally"
task :install do
  system "gem install pkg/*.gem"
end
