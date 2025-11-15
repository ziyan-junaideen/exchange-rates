# frozen_string_literal: true

require "spec_helper"

RSpec.describe ExchangeRates::Agents::ComBankExchangeRates do
  it "fetches rates as a hash", :vcr do
    rates = described_class.fetch

    expect(rates).to include("USD", "EUR")

    usd = rates.fetch("USD")
    expect(usd[:buy]).to be > 0
    expect(usd[:demand_draft_buy]).to be <= usd[:telegraphic_transfer_buy]
    expect(usd[:telegraphic_transfer_sell]).to be >= usd[:sell]
    expect(usd[:collected_at]).to be_a(Date)
  end
end
