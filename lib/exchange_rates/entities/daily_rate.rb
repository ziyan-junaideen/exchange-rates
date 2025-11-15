# frozen_string_literal: true

require "rom/struct"

module ExchangeRates
  module Entities
    # Structured representation of a single exchange rate row.
    #
    # @!attribute [r] id
    #   @return [Integer]
    # @!attribute [r] bank_code
    #   @return [String]
    # @!attribute [r] currency_code
    #   @return [String]
    # @!attribute [r] buy_rate
    #   @return [BigDecimal, nil]
    # @!attribute [r] sell_rate
    #   @return [BigDecimal, nil]
    # @!attribute [r] demand_draft_buy_rate
    #   @return [BigDecimal, nil]
    # @!attribute [r] demand_draft_sell_rate
    #   @return [BigDecimal, nil]
    # @!attribute [r] telegraphic_transfer_buy_rate
    #   @return [BigDecimal, nil]
    # @!attribute [r] telegraphic_transfer_sell_rate
    #   @return [BigDecimal, nil]
    # @!attribute [r] metadata
    #   @return [String, nil]
    # @!attribute [r] collected_at
    #   @return [Time]
    # @!attribute [r] created_at
    #   @return [Time]
    # @!attribute [r] updated_at
    #   @return [Time]
    class DailyRate < ROM::Struct
    end
  end
end
