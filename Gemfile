# frozen_string_literal: true

source "https://rubygems.org"

git_source(:github) { |repo_name| "https://github.com/#{repo_name}" }

# Specify your gem's dependencies in exchange.gemspec
gemspec

gem "ferrum"

group :development, :test do
  gem "bundler", "~> 2.5"
  gem "nokogiri"
  gem "rake", "~> 13.2"
  gem "rspec", "~> 3.13"
  gem "rubocop", "~> 1.65"
  gem "vcr"
  gem "webmock"
end
