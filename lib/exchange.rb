# frozen_string_literal: true

require "exchange_rates"

# Backwards compatibility shim so existing require "exchange" still works.
Exchange = ExchangeRates unless defined?(Exchange)
NDBExchangeRates = ExchangeRates::Agents::NDBExchangeRates unless defined?(NDBExchangeRates)
