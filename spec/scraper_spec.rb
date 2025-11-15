# frozen_string_literal: true

require "spec_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe ExchangeRates::Scraper do
  let(:dataset) { double("Dataset") }
  let(:gateway) { double("Gateway") }
  let(:container) { double("Container", gateways: { default: gateway }) }
  let(:persistence) { double("Persistence", container: container) }

  let(:successful_agent) { SuccessfulTestAgent }
  let(:failing_agent) { FailingTestAgent }

  before do
    allow(dataset).to receive(:insert)
    allow(gateway).to receive(:dataset).with(:exchange_rates).and_return(dataset)
  end

  describe "#run" do
    it "returns results for every agent" do
      scraper = described_class.new(
        agents: [successful_agent, failing_agent],
        persistence: persistence
      )

      results = scraper.run

      expect(results.size).to eq(2)
      success = results.find { |result| result.bank_code == "TST" }
      failure = results.find { |result| result.bank_code == "BROKEN" }

      expect(success.error).to be_nil
      expect(success.rates).to include("USD")
      expect(failure.error).to be_a(StandardError)
      expect(failure.rates).to be_nil
    end

    it "persists rates when save is true" do
      scraper = described_class.new(agents: [successful_agent], persistence: persistence)
      allow(Time).to receive(:now).and_return(Time.utc(2024, 1, 1))

      expect(dataset).to receive(:insert).with(
        hash_including(
          bank_code: "TST",
          currency_code: "USD",
          buy_rate: BigDecimal("360.125"),
          sell_rate: BigDecimal("365.25")
        )
      )

      scraper.run(save: true)
    end

    it "emits progress events" do
      scraper = described_class.new(agents: [successful_agent], persistence: persistence)
      listener = double("Progress", call: true)

      scraper.run(progress: listener)

      expect(listener).to have_received(:call)
        .with(:start, hash_including(bank_name: "Test Bank"))
        .once
      expect(listener).to have_received(:call)
        .with(:success, hash_including(result: an_object_having_attributes(bank_code: "TST")))
        .once
    end
  end
end
# rubocop:enable Metrics/BlockLength
