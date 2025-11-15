# frozen_string_literal: true

require "terminal-table"
require "thor"

require "exchange_rates"

module ExchangeRates
  # CLI interface powered by Thor.
  class CLI < Thor
    desc "scrape", "Scrape exchange rates with the registered agents"
    method_option :save, type: :boolean, default: false, desc: "Persist rates to the database"
    method_option :progress, type: :boolean, default: false, desc: "Show real-time progress output"
    def scrape
      progress_renderer = build_progress_renderer
      results = scraper.run(save: save?, progress: progress_renderer)

      finalize_progress(progress_renderer)
      render_summary(results)

      exit(1) if results.all?(&:error)
    end

    # rubocop:disable Metrics/BlockLength
    no_commands do
      def build_progress_renderer
        return unless progress?

        ProgressRenderer.new.tap(&:announce_banner)
      end

      def finalize_progress(renderer)
        renderer&.finish
        output.puts if renderer
      end

      def render_summary(results)
        TablePrinter.new(results, output: output).print
        print_failures(results) unless progress?
        print_persistence_note(save?)
      end

      def save?
        options[:save]
      end

      def progress?
        options[:progress]
      end

      def scraper
        @scraper ||= ExchangeRates::Scraper.new
      end

      def output
        $stdout
      end

      def print_failures(results)
        failures = results.select(&:error)
        return if failures.empty?

        output.puts
        output.puts("Failures:")
        failures.each do |failure|
          output.puts("- #{failure.bank_name}: #{failure.error.message}")
        end
      end

      def print_persistence_note(save)
        output.puts
        if save
          output.puts("Data persisted to SQLite database.")
        else
          output.puts("Preview complete. Pass --save to persist the rates.")
        end
      end
    end
    # rubocop:enable Metrics/BlockLength

    # Handles inline progress output for the scrape command.
    class ProgressRenderer
      CLEAR_LINE = "\e[2K"

      def initialize(output: $stdout)
        @output = output
        @line_active = false
      end

      def announce_banner
        output.puts(colorize("Scanning financial institutions...", :gray))
        output.puts
      end

      def call(event, payload)
        case event
        when :start
          render("Scanning #{payload[:bank_name]}...", :gray, newline: false)
        when :success
          result = payload.fetch(:result)
          count = result.rates ? result.rates.size : 0
          label = count == 1 ? "rate" : "rates"
          render("#{result.bank_name} ✅ Collected #{count} #{label}", :green)
        when :error
          result = payload.fetch(:result)
          render("#{result.bank_name} ❌ #{result.error.message}", :red)
        end
      end

      def finish
        return unless inline_supported? && @line_active

        output.print("\r#{CLEAR_LINE}")
        output.flush
        @line_active = false
      end

      private

      attr_reader :output

      def inline_supported?
        output.tty?
      end

      def render(message, color, newline: true)
        text = colorize(message, color)
        if inline_supported?
          output.print("\r#{CLEAR_LINE}#{text}")
          output.print("\n") if newline
          output.flush
          @line_active = !newline
        else
          output.puts(text)
        end
      end

      def colorize(message, color)
        return message unless inline_supported?

        code = case color
               when :gray then 90
               when :green then 32
               when :red then 31
               else 0
               end
        "\e[#{code}m#{message}\e[0m"
      end
    end

    # Formats scraper results into a terminal-table.
    class TablePrinter
      HEADERS = ["Bank", "Currency", "Buy", "Sell", "Last Updated"].freeze

      def initialize(results, output: $stdout)
        @results = results
        @output = output
        @default_timestamp = Time.now
      end

      def print
        rows = build_rows
        if rows.empty?
          output.puts("No rates collected.")
          return
        end

        table = Terminal::Table.new(headings: HEADERS, rows: rows)
        output.puts(table)
      end

      private

      attr_reader :results, :output, :default_timestamp

      def build_rows
        results.flat_map { |result| rows_for(result) }
      end

      def format_rate(value)
        return "-" if value.nil?

        format("%.4f", value.to_f)
      end

      def format_timestamp(value)
        return default_timestamp.strftime("%Y-%m-%d") if value.nil?

        value.respond_to?(:strftime) ? value.strftime("%Y-%m-%d") : value.to_s
      end

      def rows_for(result)
        return [] if result.error || result.rates.nil?

        result.rates.values.sort_by { |rate| rate[:code] }.map do |rate|
          [
            result.bank_name,
            rate[:code],
            format_rate(rate[:buy]),
            format_rate(rate[:sell]),
            format_timestamp(rate[:collected_at])
          ]
        end
      end
    end
  end
end
