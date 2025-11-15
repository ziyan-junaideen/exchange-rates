# frozen_string_literal: true

require "net/http"
require "uri"

module ExchangeRates
  module Agents
    module Support
      # Shared HTTP helpers for scraper agents.
      module HTTP
        USER_AGENT = "exchange-rates-scraper/1.0"
        DEFAULT_HEADERS = {
          "User-Agent" => USER_AGENT,
          "Accept" => "text/html"
        }.freeze

        private

        def fetch_html(url, verbose:, error_class:, headers: {})
          log(verbose, "Fetching via HTTP", url)

          uri = URI.parse(url)
          response = perform_http_request(uri, headers:)
          return response.body if response.is_a?(Net::HTTPSuccess)

          raise error_class, "Unexpected HTTP status: #{response.code}"
        rescue SocketError, Timeout::Error, Errno::ECONNREFUSED => e
          raise error_class, "Failed to fetch #{url}: #{e.message}"
        end

        def perform_http_request(uri, headers:)
          Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
            http.request(build_http_request(uri, headers:))
          end
        end

        def build_http_request(uri, headers:)
          Net::HTTP::Get.new(uri).tap do |request|
            merged_headers(headers).each { |key, value| request[key] = value }
          end
        end

        def merged_headers(custom_headers)
          DEFAULT_HEADERS.merge(normalize_headers(custom_headers))
        end

        def normalize_headers(headers)
          headers.transform_keys(&:to_s)
        end

        def log(verbose, message, detail = nil)
          return unless verbose

          suffix = detail ? ": #{detail}" : ""
          warn("[#{name || self}] #{message}#{suffix}")
        end
      end
    end
  end
end
