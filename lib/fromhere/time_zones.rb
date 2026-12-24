module Fromhere
  # Reads limits such as "based within UTC-6 to UTC+3" or "within 3 hours of London" as a range of hours from UTC.
  module TimeZones
    OFFSETS = {
      "UTC" => [0, 0], "GMT" => [0, 1], "WET" => [0, 1], "BST" => [1, 1], "UK" => [0, 1], "London" => [0, 1],
      "CET" => [1, 2], "CEST" => [2, 2], "Berlin" => [1, 2], "Central European" => [1, 2], "EET" => [2, 3],
      "Eastern" => [-5, -4], "EST" => [-5, -4], "EDT" => [-4, -4], "ET" => [-5, -4], "New York" => [-5, -4],
      "Central" => [-6, -5], "CST" => [-6, -5], "CT" => [-6, -5], "Mountain" => [-7, -6], "MST" => [-7, -6],
      "Pacific" => [-8, -7], "PST" => [-8, -7], "PT" => [-8, -7], "San Francisco" => [-8, -7], "SGT" => [8, 8],
      "JST" => [9, 9], "AEST" => [10, 11]
    }.freeze
    NUMBERS = { "one" => 1, "two" => 2, "three" => 3, "four" => 4, "five" => 5, "six" => 6 }.freeze

    ZONE = /(?<zone>#{OFFSETS.keys.sort_by { |name| -name.length }.join('|')})\b/
    SIGNED = /[+\-−–]\s?\d{1,2}(?::?[0-5]\d)?/
    COUNT = /(?<count>\d{1,2}|#{NUMBERS.keys.join('|')})/i
    HOURS = /\s*(?:h|hrs?|hours?)\b/i
    TO = %r{\s*(?:to|and|through|until|/|–|-|~)\s*}

    BETWEEN = /(?:UTC|GMT)\s?(?<low>#{SIGNED})#{TO}(?:UTC|GMT)?\s?(?<high>#{SIGNED})/
    PAIR = /(?<low>#{SIGNED})#{TO}(?<high>#{SIGNED})\s?(?:UTC|GMT)/
    WITHIN = /\bwithin\s+(?:about\s+|a\s+)?#{COUNT}(?:\s*(?:-|–|to)\s*\d+)?#{HOURS}\s+(?:of|from)\s+(?:the\s+)?#{ZONE}(?:\s?(?<shift>#{SIGNED}))?/
    AROUND = %r{\b#{ZONE}(?:\s+time\s?zone)?\s*\(?(?:±|\+/-|\+/−|\+-)\s*#{COUNT}}
    NAMED = %r{(?<!Middle )(?<!South )(?<!North )\b#{ZONE}(?:\s?(?:or|and|/|,)\s?(?<other>Eastern|Central|Mountain|Pacific|EST|CST|MST|PST))?\s+time\s?zones?}i

    # text and start say where the limit is in the sentence, range is hours from UTC.
    Zone = Struct.new(:text, :start, :range) do
      def answer(country) = TimeZones.answer(country) { |offset| range.cover?(offset) }
    end

    module_function

    # nil when the sentence names no time zones.
    def find(sentence)
      if (match = BETWEEN.match(sentence) || PAIR.match(sentence))
        ends = [hours(match[:low]), hours(match[:high])]
        Zone.new(match[0], match.begin(0), ends.min..ends.max)
      elsif (match = WITHIN.match(sentence) || AROUND.match(sentence))
        Zone.new(match[0], match.begin(0), around(match, NUMBERS[match[:count].downcase] || match[:count].to_i))
      elsif (match = NAMED.match(sentence))
        Zone.new(match[0], match.begin(0), around(match, 0))
      end
    end

    # For "European time zones": is the country on the same clock as one of these places?
    def shared(places, country)
      # Greenland would put London in the "American time zones".
      offsets = (places.flat_map(&:codes).uniq - ["GL"]).flat_map { |code| Country[code].offsets }.uniq
      answer(country) { |offset| offsets.any? { |other| (other - offset).abs <= 0.5 } }
    end

    # Yes, no, or maybe for a country so wide that only part of it fits.
    def answer(country, &)
      return :no if country.offsets.none?(&)

      country.offsets.max - country.offsets.min <= 1 || country.offsets.all?(&) ? :yes : :maybe
    end

    def around(match, count)
      names = match.names
      low, high = zone_hours(match[:zone])
      low, high = (zone_hours(match[:other]) + [low, high]).minmax if names.include?("other") && match[:other]
      shift = names.include?("shift") && match[:shift] ? hours(match[:shift]) : 0
      (low + shift - count)..(high + shift + count)
    end

    def zone_hours(name) = OFFSETS.find { |key, _| key.casecmp?(name) }.last

    def hours(signed)
      sign = signed.start_with?("+") ? 1 : -1
      digits = signed.delete("+−– :-")
      whole, minutes = digits.length > 2 ? [digits[0..-3], digits[-2..]] : [digits, "0"]
      sign * (whole.to_i + (minutes.to_i / 60.0))
    end
  end
end
