# frozen_string_literal: true

class SuccessfulTestAgent
  BANK_NAME = "Test Bank"
  BANK_CODE = "TST"

  def self.fetch(verbose: false) # rubocop:disable Lint/UnusedMethodArgument
    {
      "USD" => {
        name: "US Dollar",
        code: "USD",
        buy: 360.125,
        sell: 365.25
      }
    }
  end
end

class FailingTestAgent
  BANK_NAME = "Broken Bank"
  BANK_CODE = "BROKEN"

  def self.fetch(verbose: false) # rubocop:disable Lint/UnusedMethodArgument
    raise "boom"
  end
end
