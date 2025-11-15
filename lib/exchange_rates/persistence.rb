# frozen_string_literal: true

require "bigdecimal"
require "date"
require "fileutils"
require "rom"
require "rom/sql"
require "sequel"

require "exchange_rates/relations/daily_rate"

module ExchangeRates
  # Provides access to the application's ROM container and database location.
  module Persistence
    extend self

    DEFAULT_HOME = File.expand_path("~/.exchange_rates").freeze
    DB_FILENAME = "exchange_rates.sqlite3"

    # Returns the singleton ROM container used by the application.
    #
    # @return [ROM::Container] configured with the SQLite gateway.
    def container
      @container ||= build_container
    end

    # Clears the memoized container, closing any open gateway connections.
    # Primarily used in specs to ensure isolation between examples.
    #
    # @return [void]
    def reset!
      disconnect_gateway
      @container = nil
    end

    # Absolute path to the folder that stores the database files.
    #
    # @return [String]
    def home_dir
      custom = ENV["EXCHANGE_RATES_HOME"] || ENV.fetch("EXCHANGE_HOME", nil)
      File.expand_path(custom || DEFAULT_HOME)
    end

    # Full path to the SQLite database file.
    #
    # @return [String]
    def database_path
      File.join(home_dir, DB_FILENAME)
    end

    private

    def build_container
      ensure_filesystem!

      config = ROM::Configuration.new(:sql, database_uri)
      config.register_relation(Relations::DailyRate)

      run_migrations(config.gateways[:default].connection)

      ROM.container(config)
    end

    def database_uri
      "sqlite://#{database_path}"
    end

    def ensure_filesystem!
      FileUtils.mkdir_p(home_dir)
    end

    def run_migrations(connection)
      return if connection.table_exists?(:exchange_rates)

      create_exchange_rates_table(connection)
    end

    def disconnect_gateway
      return unless @container

      gateway = @container.gateways[:default]
      gateway&.disconnect
    end

    def create_exchange_rates_table(connection)
      connection.create_table :exchange_rates do
        primary_key :id
        column :bank_code, String, null: false
        column :currency_code, String, null: false
        column :buy_rate, BigDecimal, size: [18, 8]
        column :sell_rate, BigDecimal, size: [18, 8]
        column :demand_draft_buy_rate, BigDecimal, size: [18, 8]
        column :demand_draft_sell_rate, BigDecimal, size: [18, 8]
        column :telegraphic_transfer_buy_rate, BigDecimal, size: [18, 8]
        column :telegraphic_transfer_sell_rate, BigDecimal, size: [18, 8]
        column :metadata, :text
        column :collected_at, DateTime, null: false
        DateTime :created_at, null: false, default: Sequel::CURRENT_TIMESTAMP
        DateTime :updated_at, null: false, default: Sequel::CURRENT_TIMESTAMP

        index %i[bank_code currency_code collected_at],
              unique: true,
              name: :exchange_rates_unique_idx
        index :bank_code
        index :currency_code
      end
    end
  end
end
