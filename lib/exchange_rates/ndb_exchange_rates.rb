# frozen_string_literal: true

require "exchange_rates/agents/ndb_exchange_rates"

# Backwards-compatible wrapper with optional Ferrum support.
class NDBExchangeRates < ExchangeRates::Agents::NDBExchangeRates
  class << self
    def fetch(verbose: false, client: :http)
      case client
      when :http
        super(verbose:)
      when :ferrum
        html = fetch_with_ferrum(verbose:)
        ExchangeRates::Agents::NDBExchangeRates::RateTableParser.parse(html)
      else
        raise ArgumentError, "Unsupported client: #{client}"
      end
    end

    private

    def fetch_with_ferrum(verbose:)
      require "ferrum"

      log(verbose, "Fetching NDB rates via Ferrum", NDB_URL)

      with_browser do |browser|
        browser.goto(NDB_URL)
        browser.network.wait_for_idle(timeout: 5)
        browser.body
      end
    rescue Ferrum::Error => e
      raise FetchError, "Ferrum failed to load NDB rates: #{e.message}"
    end

    def with_browser
      browser = Ferrum::Browser.new(timeout: 15)
      yield browser
    ensure
      browser&.quit
    end

    def log(verbose, message, detail = nil)
      return unless verbose

      suffix = detail ? ": #{detail}" : ""
      warn("[NDBExchangeRates] #{message}#{suffix}")
    end
  end
end
