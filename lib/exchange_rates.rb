# frozen_string_literal: true

require "exchange_rates/version"
require "exchange_rates/agents"
require "exchange_rates/agents/ndb_exchange_rates"
require "exchange_rates/agents/boc_exchange_rates"
require "exchange_rates/agents/combank_exchange_rates"
require "exchange_rates/agents/ntb_exchange_rates"
require "exchange_rates/persistence"
require "exchange_rates/scraper"

module ExchangeRates
  class Error < StandardError; end
end
