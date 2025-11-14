# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "fileutils"

RSpec.shared_context "with temporary exchange home" do
  let(:tmp_home) { Dir.mktmpdir("exchange-home") }
  let(:original_home) { ENV.fetch("EXCHANGE_HOME", nil) }

  before do
    original_home
    ENV["EXCHANGE_HOME"] = tmp_home
    Exchange::Persistence.reset!
  end

  after do
    Exchange::Persistence.reset!
    if original_home
      ENV["EXCHANGE_HOME"] = original_home
    else
      ENV.delete("EXCHANGE_HOME")
    end
    FileUtils.remove_entry(tmp_home)
  end
end

RSpec.describe Exchange::Persistence do
  include_context "with temporary exchange home"

  describe ".container" do
    it "creates the sqlite database under the exchange home" do
      described_class.container

      expect(File.exist?(File.join(tmp_home, "exchange.sqlite3"))).to be(true)
    end

    it "creates the exchange_rates table including the bank_code column" do
      container = described_class.container
      gateway = container.gateways[:default]
      schema = gateway.connection.schema(:exchange_rates)
      columns = schema.map(&:first)

      expect(columns).to include(:bank_code, :currency_code, :collected_at)

      dataset = gateway.connection[:exchange_rates]
      inserted_id = dataset.insert(
        bank_code: "NDB",
        currency_code: "USD",
        collected_at: Time.now
      )

      expect(inserted_id).not_to be_nil
    end
  end
end
