ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)
require "bundler/setup"

if ENV["TESTBENCH_BOOTSNAP"] == "1" && ENV["RAILS_ENV"] == "test"
  require "bootsnap"
  Bootsnap.setup(cache_dir: ENV.fetch("TESTBENCH_BOOTSNAP_CACHE"), development_mode: false)
end
