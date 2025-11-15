# frozen_string_literal: true

require "spec_helper"

RSpec.describe ExchangeRates::Agents::BOCExchangeRates do
  it "fetches rates as a hash", :vcr do
    rates = described_class.fetch

    expect(rates).to include("USD", "EUR")

    usd = rates.fetch("USD")
    expect(usd[:buy]).to be > 0
    expect(usd[:sell]).to be >= usd[:buy]
    expect(usd[:telegraphic_transfer_sell]).to be >= usd[:sell]
  end
end
