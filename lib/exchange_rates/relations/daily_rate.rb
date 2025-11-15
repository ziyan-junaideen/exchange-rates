# frozen_string_literal: true

require "rom"
require "rom/sql"
require "sequel"

require "exchange_rates/entities/daily_rate"

module ExchangeRates
  module Relations
    # ROM type helpers shared across relations.
    module Types
      include ROM::SQL::Types
    end

    # Relation exposing the `exchange_rates` table.
    class DailyRate < ROM::Relation[:sql]
      schema(:exchange_rates, infer: false) do
        attribute :id, Types::Integer.meta(primary_key: true)
        attribute :bank_code, Types::String.constrained(filled: true)
        attribute :currency_code, Types::String.constrained(filled: true)
        attribute :buy_rate, Types::Decimal.optional
        attribute :sell_rate, Types::Decimal.optional
        attribute :demand_draft_buy_rate, Types::Decimal.optional
        attribute :demand_draft_sell_rate, Types::Decimal.optional
        attribute :telegraphic_transfer_buy_rate, Types::Decimal.optional
        attribute :telegraphic_transfer_sell_rate, Types::Decimal.optional
        attribute :metadata, Types::String.optional
        attribute :collected_at, Types::Time
        attribute :created_at, Types::Time
        attribute :updated_at, Types::Time

        primary_key :id
      end

      struct_namespace ExchangeRates::Entities
      auto_struct true

      dataset do
        order(Sequel.desc(:collected_at))
      end

      # Filters the relation by bank code.
      #
      # @param code [String]
      # @return [DailyRate]
      def for_bank(code)
        where(bank_code: code)
      end
    end
  end
end
