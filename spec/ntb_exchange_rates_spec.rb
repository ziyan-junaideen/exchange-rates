# frozen_string_literal: true

require "spec_helper"

RSpec.describe ExchangeRates::Agents::NTBExchangeRates do
  it "fetches rates as a hash", :vcr do
    rates = described_class.fetch

    expect(rates).to include("USD", "EUR")

    usd = rates.fetch("USD")
    expect(usd[:telegraphic_transfer_buy]).to be > 0
    expect(usd[:import_bill_rate]).to be >= usd[:telegraphic_transfer_sell]
    expect(usd[:collected_at]).to be_a(Date)
  end
end
