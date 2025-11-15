# frozen_string_literal: true

require "json"
require "ox"

require "exchange_rates/agents/support/dom_utils"
require "exchange_rates/agents/support/http"

module ExchangeRates
  module Agents
    # Provides programmatic access to exchange rates published by NDB Bank.
    #
    # @example
    #   rates = Exchange::Agents::NDBExchangeRates.fetch
    #   usd = rates["USD"]
    #   puts "USD buy: #{usd[:buy]}"
    class NDBExchangeRates
      extend Support::HTTP

      NDB_URL = "https://www.ndbbank.com/rates/exchange-rates"
      USER_AGENT = Support::HTTP::USER_AGENT
      BANK_CODE = "NDB"
      BANK_NAME = "NDB Bank"

      FetchError = Class.new(StandardError)

      # Fetches and parses exchange rates from NDB Bank.
      #
      # @param verbose [Boolean] whether to emit diagnostic messages.
      # @return [Hash{String=>Hash{Symbol=>Float,String}}] keyed by ISO currency code.
      # @raise [FetchError] when the data cannot be retrieved or parsed.
      def self.fetch(verbose: false)
        html = fetch_html(NDB_URL, verbose:, error_class: FetchError)
        RateTableParser.parse(html)
      end

      # Responsible for turning the rendered page into structured rate information.
      class RateTableParser
        include Support::DOMUtils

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
            script = find_element(root_element, tag: :script, id: "__NEXT_DATA__")
            raise FetchError, "NDB exchange data not found" unless script

            JSON.parse(text_content(script))
          rescue JSON::ParserError => e
            raise FetchError, "Unable to parse NDB JSON payload: #{e.message}"
          end
        end

        def document
          @document ||= Ox.load(html, mode: :generic, effort: :tolerant)
        rescue Ox::ParseError => e
          raise FetchError, "Unable to parse NDB HTML: #{e.message}"
        end

        def root_element
          dom_root(document)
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
  end
end

ExchangeRates::Agents.register(ExchangeRates::Agents::NDBExchangeRates)
