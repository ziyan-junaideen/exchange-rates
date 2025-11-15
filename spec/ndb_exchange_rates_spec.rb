# frozen_string_literal: true

require "spec_helper"

RSpec.describe ExchangeRates::Agents::NDBExchangeRates do
  it "fetches rates as a hash", :vcr do
    rates = described_class.fetch

    expect(rates).to include("USD", "EUR")

    usd = rates.fetch("USD")
    expect(usd).to include(
      name: "US Dollar",
      code: "USD",
      buy: 305.25,
      sell: 309.75
    )

    eur = rates.fetch("EUR")
    expect(eur[:buy]).to be > 0
    expect(eur[:sell]).to be >= eur[:buy]
  end
end
