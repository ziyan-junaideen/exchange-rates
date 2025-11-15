# frozen_string_literal: true

module ExchangeRates
  # Maintains the list of scraper agents available to the CLI and orchestrator.
  module Agents
    @registry = []

    class << self
      attr_reader :registry

      # Registers an agent class so the CLI can discover it automatically.
      #
      # @param agent_class [Class]
      # @return [void]
      def register(agent_class)
        registry << agent_class unless registry.include?(agent_class)
      end

      # @return [Array<Class>] list of registered agent classes.
      def available
        registry.dup
      end
    end
  end
end
