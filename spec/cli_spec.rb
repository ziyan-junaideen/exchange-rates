# frozen_string_literal: true

require "spec_helper"
require "exchange_rates/cli"

# rubocop:disable Metrics/BlockLength
RSpec.describe ExchangeRates::CLI do
  let(:scraper) { instance_double(ExchangeRates::Scraper) }
  let(:result) do
    ExchangeRates::Scraper::Result.new(
      agent: SuccessfulTestAgent,
      bank_name: "Test Bank",
      bank_code: "TST",
      rates: {
        "USD" => { code: "USD", buy: 360.1, sell: 365.0, collected_at: Time.utc(2024, 1, 1) }
      },
      error: nil
    )
  end

  before do
    allow(ExchangeRates::Scraper).to receive(:new).and_return(scraper)
    allow(scraper).to receive(:run).and_return([result])
  end

  describe ".start" do
    it "invokes the scraper with default options" do
      expect { described_class.start(%w[scrape]) }.to output(/Test Bank/).to_stdout
      expect(scraper).to have_received(:run).with(save: false, progress: nil)
    end

    it "enables progress rendering when the flag is passed" do
      renderer = instance_double(ExchangeRates::CLI::ProgressRenderer, announce_banner: nil,
                                                                       finish: nil)
      allow(renderer).to receive(:call)
      allow(ExchangeRates::CLI::ProgressRenderer).to receive(:new).and_return(renderer)

      described_class.start(%w[scrape --progress])

      expect(scraper).to have_received(:run).with(save: false, progress: renderer)
    end

    it "requests persistence when --save is set" do
      described_class.start(%w[scrape --save])

      expect(scraper).to have_received(:run).with(save: true, progress: nil)
    end
  end
end
# rubocop:enable Metrics/BlockLength
