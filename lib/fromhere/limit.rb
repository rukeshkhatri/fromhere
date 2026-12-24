require_relative "places"
require_relative "reason"
require_relative "time_zones"

module Fromhere
  # Weighs the places and time zones in one sentence, such as "based in the US, within the Eastern time zone".
  module Limit
    # Where the part about the place ends: "based in Spain, with trips to Mexico".
    CLOSE = /[.;!?](?:\s|\z)|\s[–—]\s|,\s(?:you|we|this|our|and\s(?:you|we|will))\b|
             \b(?:with|while|but|who|whose|which|where|because|reporting|reports?\sto|requires?|able\sto|willing|have|having|will|
             overlap\w*|occasional\w*|travel\w*|meetings?|supporting|covering|serving|for\sthe|during|
             to\s(?:support|work|lead|collaborate|join|help|meet|be|own|drive|take|cover|serve|ensure|manage|attend|expand|build))\b/xi
    # Working hours say nothing about where to live: "available during US business hours".
    HOURS = /\b(?:overlap\w*|(?:work\w*|business|office|core) (?:[\w.]+ ){0,2}hours)\b/i
    # "Based in Europe or able to work European hours"
    OR_HOURS = /\bor\s+(?:\w+\s+){0,2}(?:able|willing|available|happy|comfortable)\b/i
    # What comes before the time zone in "in Europe or the Eastern time zone".
    EITHER = /\bor\s+(?:(?:in|within|on)\s+)?(?:(?:the|a)\s+)?\z/i
    TIME_ZONE = /\btime ?zones?\b/i
    # "some countries in South America", "select US states"
    SOME = /\b(?:some|select(?:ed)?|certain|several|many|most|specific|limited)\s(?:\w+\s){0,4}\z/i
    BEYOND = /\b(?:and beyond|etc|or (?:a |any )?(?:similar|comparable) (?:country|region|location|time ?zone))\b/i

    module_function

    # matches are the rules that fit the sentence. Their "where" is the part after "based in", "open to" and so on.
    # Returns a Finding, or nil when that part names no place and no time zone.
    def weigh(sentence, matches, country, whole: false)
      answer, about, named = decide(sentence, matches.map { |match| match[:where] }, country, whole)
      answer && Finding.new(answer: answer, about: about, named: named, near: clause(matches.first))
    end

    # From "must be based in" up to the first few places.
    def clause(match) = match[0][0, match.begin(:where) - match.begin(0) + 25]

    def decide(sentence, wheres, country, whole)
      hours = sentence.match?(HOURS)
      return if wheres.empty? || (hours && sentence.match?(OR_HOURS))

      zone = TimeZones.find(sentence) unless hours
      parts = clauses(wheres, zone, whole)
      places = parts.flat_map { |part| Places.in(part) }
      on_the_clock = parts.any? { |part| part.match?(TIME_ZONE) && Places.in(part).any? }

      clock = zone ? zone.answer(country) : (TimeZones.shared(places, country) if on_the_clock)
      return clock && [clock, :zone, false] if places.empty? || on_the_clock

      home = home_answer(parts, places, sentence, country)
      clock ? join(home, clock, either: sentence[0, zone.start].match?(EITHER)) : home
    end

    # The parts that are about places, without the time zone.
    def clauses(wheres, zone, whole)
      parts = wheres.map { |where| zone ? where.sub(zone.text, " ") : where }
      parts = parts.map { |part| cut(part) } unless whole
      parts.grep_v(HOURS)
    end

    def cut(where) = where[0, where.index(CLOSE) || where.length]

    def home_answer(parts, places, sentence, country)
      named = Places.named?(places, country)
      case Places.answer(places, country)
      when :no then [sentence.match?(BEYOND) ? :maybe : :no, :home, false]
      when :maybe then [:maybe, :home, false]
      else
        covering = places.select { |place| place.codes.include?(country.code) }
        return [:maybe, :part, named] if covering.all?(&:local?)
        return [:maybe, :home, false] if covering.all? { |place| spelled_out?(place, places) }

        [covering.all? { |place| some?(place, parts) } ? :maybe : :yes, :home, named]
      end
    end

    # "The EU: Spain, Italy, Portugal and Poland" is hardly all of the EU.
    def spelled_out?(region, places)
      return false unless region.kind == :region

      places.select { |place| place.kind == :country }.flat_map(&:codes).uniq.count { |code| region.codes.include?(code) } >= 3
    end

    def some?(place, parts)
      parts.any? { |part| (index = part.index(place.text)) && part[0, index].match?(SOME) }
    end

    # Both have to fit, or just one of them for "in Europe or the Eastern time zone".
    def join(home, clock, either:)
      order = either ? %i[yes maybe no] : %i[no maybe yes]
      order.index(clock) < order.index(home.first) ? [clock, :zone, home.last] : home
    end
  end
end
