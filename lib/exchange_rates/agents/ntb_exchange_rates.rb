# frozen_string_literal: true

require "date"
require "ox"

require "exchange_rates/agents/support/dom_utils"
require "exchange_rates/agents/support/http"

module ExchangeRates
  module Agents
    # Scrapes exchange rates published by Nations Trust Bank.
    # Documentation updated: 2025-11-15.
    class NTBExchangeRates
      extend Support::HTTP

      NTB_URL = "https://www.nationstrust.com/foreign-exchange-rates"
      BANK_CODE = "NTB"
      BANK_NAME = "Nations Trust Bank"
      COLUMNS_PER_ROW = 8

      FetchError = Class.new(StandardError)

      # Fetches and parses exchange rates from Nations Trust Bank.
      #
      # @param verbose [Boolean] whether to log HTTP operations.
      # @return [Hash{String => Hash}]
      def self.fetch(verbose: false)
        html = fetch_html(NTB_URL, verbose:, error_class: FetchError)
        RateTableParser.new(html).parse
      end

      # Parses the NTB rates table using Ox, tolerating their malformed markup.
      class RateTableParser
        include Support::DOMUtils

        def initialize(html)
          @html = html
        end

        def parse
          parse_with_ox || parse_with_nokogiri || raise(FetchError, "NTB rate table not found")
        end

        private

        attr_reader :html

        def parse_with_ox
          rows = ox_rows
          return if rows.empty?

          result = build_rates(rows)
          result unless result.empty? || result.size <= 1
        rescue FetchError
          nil
        end

        def parse_with_nokogiri
          require "nokogiri"

          document = Nokogiri::HTML.parse(html)
          table = document.css("table").first
          return unless table

          body = table.at("tbody") || table
          rows = body.css("tr")
          rows = fallback_rows_from_nokogiri(body) if rows.empty?

          build_rates(rows)
        rescue LoadError => e
          raise FetchError, "Nokogiri not available for fallback parsing: #{e.message}"
        end

        def fallback_rows_from_nokogiri(node)
          node.css("td").each_slice(COLUMNS_PER_ROW).to_a
        end

        def build_rates(rows)
          builder = EntryBuilder.new(html)

          rows.each_with_object({}) do |row, acc|
            cells = extract_cells(row)
            next unless valid_cells?(cells)

            entry = builder.build(cells)
            acc[entry[:code]] = entry if entry
          end
        end

        def document
          @document ||= Ox.load(html, mode: :generic, effort: :tolerant)
        rescue Ox::ParseError => e
          raise FetchError, "Unable to parse NTB HTML: #{e.message}"
        end

        def ox_rows
          section = table_section
          tr_rows = each_element(section).select { |node| element_named?(node, :tr) }
          return tr_rows unless tr_rows.empty?

          grouped_rows(section)
        end

        def table_section
          table = find_element(dom_root(document), tag: :table)
          raise FetchError, "NTB rate table not found" unless table

          table.nodes.find { |node| element_named?(node, :tbody) } || table
        end

        def grouped_rows(section)
          cells = each_element(section).select { |node| element_named?(node, :td) }
          raise FetchError, "NTB rate cells not found" if cells.empty?

          cells.each_slice(COLUMNS_PER_ROW).select { |slice| slice.size == COLUMNS_PER_ROW }
        end

        def extract_cells(row)
          return row if row.is_a?(Array)

          if row.is_a?(Ox::Element)
            row.nodes.select { |node| element_named?(node, :td) }
          elsif row.respond_to?(:css)
            row.css("td")
          else
            Array(row)
          end
        end

        def valid_cells?(cells)
          cells && cells.size == COLUMNS_PER_ROW
        end

        def cell_text(cell)
          case cell
          when Ox::Element
            text_content(cell)
          else
            cell.respond_to?(:text) ? cell.text : cell.to_s
          end
        end
      end

      # Builds normalized rate hashes from parsed NTB table cells.
      class EntryBuilder
        include Support::DOMUtils

        RATE_INDICES = {
          buy: 1,
          sell: 2,
          demand_draft_buy: 3,
          demand_draft_sell: 4,
          telegraphic_transfer_buy: 5,
          telegraphic_transfer_sell: 6,
          import_bill_rate: 7
        }.freeze

        def initialize(html)
          @html = html
        end

        def build(cells)
          code = normalize_code(cell_text(cells[0]))
          return if code.empty?

          base_entry(code).merge(rate_values_from(cells))
        end

        private

        attr_reader :html

        def base_entry(code)
          { name: code, code:, collected_at: collected_at }
        end

        def rate_values_from(cells)
          RATE_INDICES.transform_values do |index|
            decimal(cell_text(cells[index]))
          end
        end

        def normalize_code(text)
          text.to_s.gsub(/\s+/, "").upcase
        end

        def decimal(value)
          cleaned = value.to_s.gsub(/[\s,]/, "")
          return nil if cleaned.empty? || cleaned == "-"

          Float(cleaned)
        rescue ArgumentError
          nil
        end

        def cell_text(cell)
          case cell
          when Ox::Element
            text_content(cell)
          else
            cell.respond_to?(:text) ? cell.text : cell.to_s
          end
        end

        def collected_at
          return @collected_at if defined?(@collected_at)

          match = html.match(/as at\s+(\d{2}-[A-Za-z]{3}-\d{4})/i)
          @collected_at = match ? Date.strptime(match[1], "%d-%b-%Y") : nil
        rescue ArgumentError
          @collected_at = nil
        end
      end
    end
  end
end

ExchangeRates::Agents.register(ExchangeRates::Agents::NTBExchangeRates)
