# frozen_string_literal: true

require "net/http"
require "ox"

module Exchange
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
      BOC_URL = "https://www.boc.lk/rates-tariff"
      USER_AGENT = "exchange-rates-scraper/1.0"

      FetchError = Class.new(StandardError)

      # Fetches and parses exchange rates from Bank of Ceylon.
      #
      # @param verbose [Boolean] whether to emit diagnostic messages.
      # @return [Hash{String=>Hash{Symbol=>Float,nil}}]
      def self.fetch(verbose: false)
        html = fetch_with_http(verbose:)
        RateTableParser.parse(html)
      end

      class << self
        private

        def fetch_with_http(verbose:)
          log(verbose, "Fetching BoC rates via HTTP", BOC_URL)

          uri = URI.parse(BOC_URL)
          response = perform_http_request(uri)
          unless response.is_a?(Net::HTTPSuccess)
            raise FetchError, "Unexpected HTTP status: #{response.code}"
          end

          response.body
        rescue SocketError, Timeout::Error, Errno::ECONNREFUSED => e
          raise FetchError, "Failed to fetch BoC rates: #{e.message}"
        end

        def perform_http_request(uri)
          Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
            http.request(build_http_request(uri))
          end
        end

        def build_http_request(uri)
          Net::HTTP::Get.new(uri).tap do |request|
            request["User-Agent"] = USER_AGENT
            request["Accept"] = "text/html"
          end
        end

        def log(verbose, message, detail = nil)
          return unless verbose

          suffix = detail ? ": #{detail}" : ""
          warn("[Exchange::Agents::BOCExchangeRates] #{message}#{suffix}")
        end
      end

      # Shared DOM traversal helpers for Ox nodes.
      module DOMUtils
        private

        def text_content(node)
          case node
          when Ox::Element
            node.nodes.map { |child| text_content(child) }.join
          when String
            node
          else
            ""
          end
        end

        def element_named?(node, name)
          node.is_a?(Ox::Element) && node.name.to_s == name.to_s
        end

        def css_class?(node, class_name)
          return false unless node.is_a?(Ox::Element)

          classes = node[:class]
          return false unless classes

          classes.split(/\s+/).include?(class_name)
        end

        def each_element(node)
          return enum_for(__method__, node) unless block_given?

          stack = Array(node)
          until stack.empty?
            current = stack.pop
            next unless current.is_a?(Ox::Element)

            yield current
            current.nodes.reverse_each do |child|
              stack << child if child.is_a?(Ox::Element)
            end
          end
        end
      end

      # Turns the Bank of Ceylon rates table into structured data.
      class RateTableParser
        include DOMUtils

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
          document.respond_to?(:root) ? document.root : document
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
          each_element(root_element).find do |element|
            element_named?(element, :table) && css_class?(element, "light-table")
          end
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
