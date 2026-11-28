source "https://rubygems.org"
ruby "4.0.10"

gem "rails", "8.1.4.1"
gem "pg", "~> 1.5"
gem "bcrypt", "3.1.22"
gem "puma", ">= 5.0"
gem "propshaft"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "tzinfo-data", platforms: %i[windows jruby]

group :development, :test do
  gem "rspec-rails", "~> 8.1.0"
  gem "factory_bot_rails"
end

group :test do
  gem "capybara"
  gem "selenium-webdriver"
  gem "turnip", "~> 4.4", require: false
end
