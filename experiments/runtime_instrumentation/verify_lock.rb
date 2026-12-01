# frozen_string_literal: true
require "bundler"
base, experiment = ARGV.map do |path|
  Bundler::LockfileParser.new(File.read(path)).specs.map { |spec| [spec.name, spec.version.to_s, spec.platform.to_s] }
end
missing = base - experiment
abort "Experiment changed baseline locked dependencies: #{missing.inspect}" unless missing.empty?
