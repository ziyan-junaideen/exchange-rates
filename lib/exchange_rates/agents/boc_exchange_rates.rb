# frozen_string_literal: true

require "ox"

require "exchange_rates/agents/support/dom_utils"
require "exchange_rates/agents/support/http"

module ExchangeRates
  module Agents
    # Scrapes exchange rates published by the Bank of Ceylon.
    #
    # Documentation updated: 2025-11-15.
    #
    # @example
    #   rates = Exchange::Agents::BOCExchangeRates.fetch
    #   usd = rates["USD"]
    #   puts "USD telegraphic transfer sell: #{usd[:telegraphic_transfer_sell]}"
    class BOCExchangeRates
      extend Support::HTTP

      BOC_URL = "https://www.boc.lk/rates-tariff"
      USER_AGENT = Support::HTTP::USER_AGENT
      BANK_CODE = "BOC"
      BANK_NAME = "Bank of Ceylon"

      FetchError = Class.new(StandardError)

      # Fetches and parses exchange rates from Bank of Ceylon.
      #
      # @param verbose [Boolean] whether to emit diagnostic messages.
      # @return [Hash{String=>Hash{Symbol=>Float,nil}}]
      def self.fetch(verbose: false)
        html = fetch_html(BOC_URL, verbose:, error_class: FetchError)
        RateTableParser.parse(html)
      end

      # Turns the Bank of Ceylon rates table into structured data.
      class RateTableParser
        include Support::DOMUtils

        def self.parse(html)
          new(html).parse
        end

        def initialize(html)
          @html = html
        end

        def parse
          table_rows.each_with_object({}) do |row, acc|
            entry = build_entry(row)
            acc[entry[:code]] = entry if entry
          end
        end

        private

        attr_reader :html

        def document
          @document ||= Ox.load(html, mode: :generic, effort: :tolerant)
        rescue Ox::ParseError => e
          raise FetchError, "Unable to parse BoC HTML: #{e.message}"
        end

        def root_element
          dom_root(document)
        end

        def table_rows
          table = locate_table
          raise FetchError, "BoC rate table not found" unless table

          tbody = table.nodes.find { |node| element_named?(node, :tbody) }
          section = tbody || table

          rows = section.nodes.select { |node| element_named?(node, :tr) }
          raise FetchError, "BoC rate rows not found" if rows.empty?

          rows
        end

        def locate_table
          find_element(root_element, tag: :table) { |element| css_class?(element, "light-table") }
        end

        def build_entry(row)
          cells = row.nodes.select { |node| element_named?(node, :td) }
          return if cells.size < 7

          code = extract_code(cells.first)
          return if code.empty?

          {
            name: extract_name(cells.first, code),
            code: code,
            buy: decimal_at(cells, 1),
            sell: decimal_at(cells, 2),
            demand_draft_buy: decimal_at(cells, 3),
            demand_draft_sell: decimal_at(cells, 4),
            telegraphic_transfer_buy: decimal_at(cells, 5),
            telegraphic_transfer_sell: decimal_at(cells, 6)
          }
        end

        def extract_name(cell, code)
          text = text_content(cell)
          clean = text.gsub(/\s+/, " ").strip
          return code if clean.empty?

          clean
        end

        def extract_code(cell)
          text = text_content(cell)
          code = text.split(/\s+/).reject(&:empty?).last.to_s
          code.strip
        end

        def decimal_at(cells, index)
          cell = cells[index]
          value = text_content(cell)
          parse_decimal(value)
        end

        def parse_decimal(value)
          cleaned = value.to_s.strip
          return nil if cleaned.empty? || cleaned == "-"

          number = cleaned.delete(",")
          Float(number)
        rescue ArgumentError
          nil
        end
      end
    end
  end
end

ExchangeRates::Agents.register(ExchangeRates::Agents::BOCExchangeRates)
