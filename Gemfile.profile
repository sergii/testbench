eval_gemfile File.expand_path("Gemfile", __dir__)

group :test do
  gem "test-prof", "1.6.4", require: false
end
