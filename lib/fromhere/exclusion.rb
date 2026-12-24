require_relative "limit"

module Fromhere
  # Reads sentences about the places a job is not open to: "we can't hire in California", "anywhere outside the EU".
  module Exclusion
    IN = /(?:in|from|within|living in|based in)/i
    RULES = [
      /\b(?:unable|unlikely|not able|cannot|can.?t|do not|don.t|won.t)\b.{0,40}?\b(?:hire|hiring|consider\w*|accept\w*|employ)\b.{0,60}?\b#{IN}\b(?<where>.+)/i,
      /\bnot (?:currently |yet )?(?:hiring|considering|accepting)\b.{0,60}?\b#{IN}\b(?<where>.+)/i,
      /\b(?:except(?: for)?|excluding|with the exception of|not (?:available|open|eligible) (?:in|to|for))\b(?<where>.+)/i
    ].freeze
    OUTSIDE = /\boutside(?: of)?\b(?<where>.+)/i
    # "We can't sponsor visas for the US" is no exclusion.
    VISAS = /\b(?:sponsor\w*|visas?|relocat\w*)\b/i

    module_function

    def in?(sentence) = RULES.any? { |rule| sentence.match?(rule) } && !sentence.match?(VISAS)

    # Returns nil when the country isn't one of those places.
    def weigh(sentence, country)
      outside = OUTSIDE.match(sentence)
      return Limit.weigh(sentence, [outside], country) if outside

      match = RULES.filter_map { |rule| rule.match(sentence) }.first
      places = Places.in(Limit.cut(match[:where]))
      return unless Places.answer(places, country) == :yes

      # "Not in California" is no answer for the whole of the US.
      whole = places.any? { |place| !place.local? && place.codes.include?(country.code) }
      Finding.new(answer: whole ? :no : :hint, about: :excluded, named: true, near: Limit.clause(match))
    end
  end
end
