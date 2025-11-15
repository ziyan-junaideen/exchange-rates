# frozen_string_literal: true

require "exchange/version"
require "exchange/agents"
require "exchange/agents/ndb_exchange_rates"
require "exchange/agents/boc_exchange_rates"
require "exchange/agents/combank_exchange_rates"
require "exchange/persistence"
require "exchange/scraper"

module Exchange
  class Error < StandardError; end
  # Your code goes here...
end

# Temporary backwards-compatible alias; prefer Exchange::Agents::NDBExchangeRates.
NDBExchangeRates = Exchange::Agents::NDBExchangeRates
