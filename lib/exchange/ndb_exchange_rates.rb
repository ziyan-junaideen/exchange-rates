# frozen_string_literal: true

require "json"
require "net/http"
require "nokogiri"

# Provides programmatic access to exchange rates published by NDB Bank.
#
# @example
#   rates = NDBExchangeRates.fetch
#   usd = rates["USD"]
#   puts "USD buy: #{usd[:buy]}"
class NDBExchangeRates
  NDB_URL = "https://www.ndbbank.com/rates/exchange-rates"
  USER_AGENT = "exchange-rates-scraper/1.0"

  FetchError = Class.new(StandardError)

  # Fetches and parses exchange rates from NDB Bank.
  #
  # @param verbose [Boolean] whether to emit diagnostic messages.
  # @param client [Symbol] :http (default) uses Net::HTTP, :ferrum uses a headless browser.
  # @return [Hash{String=>Hash{Symbol=>Float,String}}] keyed by ISO currency code.
  # @raise [FetchError] when the data cannot be retrieved or parsed.
  def self.fetch(verbose: false, client: :http)
    html = case client
           when :http
             fetch_with_http(verbose:)
           when :ferrum
             fetch_with_ferrum(verbose:)
           else
             raise ArgumentError, "Unsupported client: #{client}"
           end

    parse_rates_from_html(html)
  end

  class << self
    private

    def fetch_with_http(verbose:)
      log(verbose, "Fetching NDB rates via HTTP", NDB_URL)

      uri = URI.parse(NDB_URL)
      response = perform_http_request(uri)
      unless response.is_a?(Net::HTTPSuccess)
        raise FetchError, "Unexpected HTTP status: #{response.code}"
      end

      response.body
    rescue SocketError, Timeout::Error, Errno::ECONNREFUSED => e
      raise FetchError, "Failed to fetch NDB rates: #{e.message}"
    end

    def perform_http_request(uri)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
        http.request(build_http_request(uri))
      end
    end

    def build_http_request(uri)
      Net::HTTP::Get.new(uri).tap { |request| request["User-Agent"] = USER_AGENT }
    end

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

    def parse_rates_from_html(html)
      RateTableParser.parse(html)
    end

    def log(verbose, message, detail = nil)
      return unless verbose

      suffix = detail ? ": #{detail}" : ""
      warn("[NDBExchangeRates] #{message}#{suffix}")
    end
  end

  # Responsible for turning the rendered page into structured rate information.
  class RateTableParser
    def self.parse(html)
      new(html).parse
    end

    def initialize(html)
      @html = html
    end

    def parse
      rows.each_with_object({}) do |row, acc|
        entry = build_rate_entry(row["columns"] || [])
        acc[entry[:code]] = entry if entry
      end
    end

    private

    attr_reader :html

    def rows
      rates_block = locate_rates_block
      rows = rates_block.dig("data", "body", "rows")
      raise FetchError, "Rates rows not found" unless rows

      rows
    end

    def locate_rates_block
      blocks = parsed_data.dig("props", "pageProps", "page", "pageContent", "main", "blocks")
      raise FetchError, "NDB exchange data missing from payload" unless blocks

      block = blocks.find { |candidate| candidate["type"] == "rates" }
      raise FetchError, "Rates block not found" unless block

      block
    end

    def parsed_data
      @parsed_data ||= begin
        document = Nokogiri::HTML(html)
        script = document.at_css("#__NEXT_DATA__")
        raise FetchError, "NDB exchange data not found" unless script

        JSON.parse(script.text)
      rescue JSON::ParserError => e
        raise FetchError, "Unable to parse NDB JSON payload: #{e.message}"
      end
    end

    def build_rate_entry(columns)
      return if columns.size < 4

      code = description_at(columns, 1)
      return if code.empty?

      {
        name: description_at(columns, 0),
        code: code,
        buy: numeric(description_at(columns, 2)),
        sell: numeric(description_at(columns, 3)),
        demand_draft_buy: numeric(description_at(columns, 4)),
        demand_draft_sell: numeric(description_at(columns, 5)),
        telegraphic_transfer_buy: numeric(description_at(columns, 6)),
        telegraphic_transfer_sell: numeric(description_at(columns, 7))
      }
    end

    def description_at(columns, index)
      cell = columns[index]
      return "" unless cell.is_a?(Hash)

      value = cell["description"]
      value.to_s.strip
    end

    def numeric(value)
      return nil if value.nil?

      number = value.to_s.delete(",").strip
      return nil if number.empty?

      Float(number)
    rescue ArgumentError
      nil
    end
  end
end
