# Exchange

Exchange is a Ruby 3.4+ toolkit for scraping and storing exchange rates published by local banks. It ships with scrapers such as `Exchange::Agents::NDBExchangeRates`, `Exchange::Agents::BOCExchangeRates`, and `Exchange::Agents::ComBankExchangeRates`, plus a lightweight persistence layer powered by [ROM](https://rom-rb.org) and SQLite.

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'exchange'
```

And then execute:

    $ bundle

Or install it yourself as:

    $ gem install exchange

## Usage

```ruby
require "exchange"

container = Exchange::Persistence.container
rates_relation = container.relations[:exchange_rates]

Exchange::Agents::NDBExchangeRates.fetch.each_value do |rate|
    container.gateways[:default]
                     .dataset(:exchange_rates)
                     .insert(
                         bank_code: "NDB",
                         currency_code: rate[:code],
                         buy_rate: rate[:buy],
                         sell_rate: rate[:sell],
                         demand_draft_buy_rate: rate[:demand_draft_buy],
                         demand_draft_sell_rate: rate[:demand_draft_sell],
                         telegraphic_transfer_buy_rate: rate[:telegraphic_transfer_buy],
                         telegraphic_transfer_sell_rate: rate[:telegraphic_transfer_sell],
                         collected_at: Time.now
                     )
end

rates_relation.for_bank("NDB").to_a #=> Array of structs ordered by collected_at

boc_rates = Exchange::Agents::BOCExchangeRates.fetch
boc_rates["USD"]
# => { name: "USD", code: "USD", buy: 307.12, sell: 312.40, ... }

scraper = Exchange::Scraper.new
scraper.run(save: true)
```

### Agent helpers

All HTTP-based agents extend `Exchange::Agents::Support::HTTP`, which centralizes Net::HTTP configuration, headers, and verbose logging. Parsers that work with HTML should include `Exchange::Agents::Support::DOMUtils` to traverse Ox nodes without reimplementing common helpers such as `find_element` or `text_content`.

### Bundled agents

- `Exchange::Agents::NDBExchangeRates` – loads the JSON payload embedded on NDB Bank's site.
- `Exchange::Agents::BOCExchangeRates` – scrapes `table.light-table` from the Bank of Ceylon page with Ox.
- `Exchange::Agents::ComBankExchangeRates` – parses Commercial Bank's exchange-rate table, using Ox first and falling back to Nokogiri only when their markup breaks XML parsing. The table's Cheques column is exposed as the `demand_draft_*` fields.

```

## Command line interface

Use the bundled Thor CLI to run every registered agent in one go:

```

bundle exec exe/exchange scrape --progress

```

- `--progress` draws a live status line for each bank (✅ success, ❌ error).
- `--save` persists all successful rates into the SQLite database under `~/.exchange`.
- Without `--save`, the command operates in preview mode and simply renders the Terminal Table summary output.

The summary table includes `Bank`, `Currency`, `Buy`, `Sell`, and `Last Updated` columns. Rows are generated from each agent’s parsed rates, so adding new agents automatically expands the CLI output without further wiring.
```

### Persistence and storage location

- Databases are stored under `~/.exchange` by default. The application will create the folder and the `exchange.sqlite3` file automatically.
- Override the location by exporting `EXCHANGE_HOME` before running the CLI or specs.
- The `exchange_rates` table includes the bank code, currency code, and numeric columns for buy, sell, demand draft, and telegraphic transfer rates, plus timestamps to track when data was collected.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and tags, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/[USERNAME]/exchange. This project is intended to be a safe, welcoming space for collaboration, and contributors are expected to adhere to the [Contributor Covenant](http://contributor-covenant.org) code of conduct.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).

## Code of Conduct

Everyone interacting in the Exchange project’s codebases, issue trackers, chat rooms and mailing lists is expected to follow the [code of conduct](https://github.com/[USERNAME]/exchange/blob/master/CODE_OF_CONDUCT.md).
