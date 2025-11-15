# frozen_string_literal: true

require "bigdecimal"
require "json"

module ExchangeRates
  # Coordinates running multiple scraper agents and persisting results.
  class Scraper
    Result = Struct.new(:agent, :bank_name, :bank_code, :rates, :error, keyword_init: true)

    def initialize(agents: ExchangeRates::Agents.available, persistence: ExchangeRates::Persistence)
      @agents = agents
      @persistence = persistence
    end

    # Runs all configured agents.
    #
    # @param save [Boolean] whether to persist successful results
    # @param progress [#call, nil] optional listener that receives progress events
    # @return [Array<Result>]
    def run(save: false, progress: nil)
      results = agents.map { |agent| run_agent(agent, progress) }
      persist(results) if save
      results
    end

    private

    attr_reader :agents, :persistence

    def run_agent(agent, progress)
      progress&.call(:start, agent: agent, bank_name: bank_name(agent))

      rates = agent.fetch(verbose: !progress.nil?)

      result = Result.new(
        agent: agent,
        bank_name: bank_name(agent),
        bank_code: bank_code(agent),
        rates: rates,
        error: nil
      )

      progress&.call(:success, result: result)
      result
    rescue StandardError => e
      result = Result.new(
        agent: agent,
        bank_name: bank_name(agent),
        bank_code: bank_code(agent),
        error: e
      )
      progress&.call(:error, result: result)
      result
    end

    def bank_name(agent)
      agent.const_defined?(:BANK_NAME) ? agent.const_get(:BANK_NAME) : agent.name
    end

    def bank_code(agent)
      agent.const_defined?(:BANK_CODE) ? agent.const_get(:BANK_CODE) : agent.name.split("::").last
    end

    def persist(results)
      dataset = persistence.container.gateways[:default].dataset(:exchange_rates)
      timestamp = Time.now

      results.each do |result|
        persist_result(result, dataset, timestamp)
      end
    end

    def persist_result(result, dataset, timestamp)
      return if result.error || result.rates.nil?

      result.rates.each_value do |rate|
        dataset.insert(row_attributes(result, rate, timestamp))
      end
    end

    def row_attributes(result, rate, timestamp)
      {
        bank_code: result.bank_code,
        currency_code: rate[:code],
        buy_rate: decimal(rate[:buy]),
        sell_rate: decimal(rate[:sell]),
        demand_draft_buy_rate: decimal(rate[:demand_draft_buy]),
        demand_draft_sell_rate: decimal(rate[:demand_draft_sell]),
        telegraphic_transfer_buy_rate: decimal(rate[:telegraphic_transfer_buy]),
        telegraphic_transfer_sell_rate: decimal(rate[:telegraphic_transfer_sell]),
        metadata: metadata_for(rate),
        collected_at: timestamp
      }
    end

    def decimal(value)
      return nil if value.nil?

      BigDecimal(value.to_s)
    end

    def metadata_for(rate)
      JSON.dump(name: rate[:name])
    end
  end
end
