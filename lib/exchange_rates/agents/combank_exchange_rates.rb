# frozen_string_literal: true

require "date"
require "ox"

require "exchange_rates/agents/support/dom_utils"
require "exchange_rates/agents/support/http"

module ExchangeRates
  module Agents
    # Scrapes exchange rates published by Commercial Bank of Ceylon (ComBank).
    # Documentation updated: 2025-11-15.
    class ComBankExchangeRates
      extend Support::HTTP

      COMBANK_URL = "https://www.combank.lk/rates-tariff#exchange-rates"
      BANK_CODE = "COMB"
      BANK_NAME = "Commercial Bank of Ceylon"

      FetchError = Class.new(StandardError)

      CURRENCY_CODE_MAP = {
        "US DOLLARS" => "USD",
        "EURO" => "EUR",
        "STERLING POUNDS" => "GBP",
        "JAPANESE YEN" => "JPY",
        "SINGAPORE DOLLARS" => "SGD",
        "AUSTRALIAN DOLLARS" => "AUD",
        "SWISS FRANCS" => "CHF",
        "KUWAITI DINARS" => "KWD",
        "OMANI RIYALS" => "OMR",
        "SAUDI ARABIAN RIYALS" => "SAR",
        "UAE DIRHAMS" => "AED",
        "QATAR RIYALS" => "QAR",
        "JORDANIAN DINARS" => "JOD",
        "BAHRAIN DINARS" => "BHD",
        "INDIAN RUPEES" => "INR",
        "CANADIAN DOLLAR" => "CAD",
        "NEW ZEALAND DOLLARS" => "NZD"
      }.freeze

      # Fetches and parses exchange rates from ComBank.
      #
      # @param verbose [Boolean] whether to log HTTP operations
      # @return [Hash{String=>Hash}]
      def self.fetch(verbose: false)
        html = fetch_html(COMBANK_URL, verbose:, error_class: FetchError)
        RateTableParser.new(html, verbose:).parse
      end

      # Extracts rate rows from the fetched HTML, attempting Ox parsing first
      # before falling back to Nokogiri for malformed markup.
      # rubocop:disable Metrics/ClassLength
      class RateTableParser
        include Support::DOMUtils

        RATE_FIELD_MAP = {
          buy: 1,
          sell: 2,
          demand_draft_buy: 3,
          demand_draft_sell: 4,
          telegraphic_transfer_buy: 5,
          telegraphic_transfer_sell: 6
        }.freeze

        def initialize(html, verbose: false)
          @html = html
          @verbose = verbose
        end

        def parse
          parse_with_ox || parse_with_nokogiri || raise(FetchError, "ComBank rate table not found")
        end

        private

        attr_reader :html, :verbose

        def parse_with_ox
          document = Ox.load(html, mode: :generic, effort: :tolerant)
          table = locate_table(dom_root(document))
          return unless table

          build_from_ox(table)
        rescue Ox::ParseError => e
          log_fallback(:ox, e.message)
          nil
        end

        def parse_with_nokogiri
          require "nokogiri"

          document = Nokogiri::HTML.parse(html)
          table = document.at_css("#exchange-rates div.table-container table")
          return unless table

          build_from_nokogiri(table)
        rescue LoadError => e
          raise FetchError, "Nokogiri not available for fallback parsing: #{e.message}"
        end

        def locate_table(root)
          exchange_section = find_element(root, tag: :div, id: "exchange-rates")
          return unless exchange_section

          find_element(exchange_section, tag: :table) do |element|
            css_class?(element, "with-border")
          end
        end

        def build_from_ox(table)
          rows = table.nodes.select { |node| element_named?(node, :tr) }
          build_rates(rows) do |row|
            row.nodes.select { |node| element_named?(node, :td) }
          end
        end

        def build_from_nokogiri(table)
          rows = table.css("tr")
          build_rates(rows) do |row|
            row.css("td")
          end
        end

        def build_rates(rows)
          rows.each_with_object({}) do |row, acc|
            cells = yield(row)
            next unless valid_row?(cells)

            entry = build_entry(cells)
            acc[entry[:code]] = entry if entry
          end
        end

        def valid_row?(cells)
          cells && cells.size == 7
        end

        def build_entry(cells)
          name = normalize_text(cell_text(cells[0]))
          code = CURRENCY_CODE_MAP[name.upcase]
          return unless code

          {
            name: name,
            code: code,
            collected_at: collected_at
          }.merge(rate_values_from(cells))
        end

        def rate_values_from(cells)
          RATE_FIELD_MAP.transform_values do |index|
            decimal(cell_text(cells[index]))
          end
        end

        def decimal(value)
          cleaned = normalize_text(value).tr(",", "")
          return nil if cleaned.empty?

          Float(cleaned)
        rescue ArgumentError
          nil
        end

        def collected_at
          return @collected_at if defined?(@collected_at)

          match = html.match(/as at\s+(\d{4}-\d{2}-\d{2})/i)
          @collected_at = match ? Date.parse(match[1]) : nil
        end

        def normalize_text(text)
          text.to_s.gsub(/\s+/, " ").strip
        end

        def cell_text(cell)
          case cell
          when Ox::Element
            text_content(cell)
          else
            cell.respond_to?(:text) ? cell.text : cell.to_s
          end
        end

        def log_fallback(parser, message)
          return unless verbose

          warn("[ComBankExchangeRates] #{parser} parser failed: #{message}")
        end
      end
      # rubocop:enable Metrics/ClassLength
    end
  end
end

ExchangeRates::Agents.register(ExchangeRates::Agents::ComBankExchangeRates)
