require_relative "country"

module Fromhere
  # Finds countries, regions, states and cities in a piece of text.
  #
  #   Places.in("Remote - Europe or Canada").map(&:text)  # => ["Europe", "Canada"]
  #
  # codes are the countries a place covers. maybe are countries that only some people count as part of it:
  # Turkey is in some companies' "Europe" and not in others'.
  module Places
    Place = Struct.new(:text, :codes, :maybe, :kind) do
      # Only a part of a country: a city, a state, the TX in "Austin, TX" (but not the DE in "Berlin (DE)").
      def local? = %i[city state].include?(kind) || (kind == :code && codes != [text])
    end

    WORD = /\p{L}[\p{L}\p{M}\p{N}.'’]*|\S/
    ACRONYM = /\A(?:\p{Lu}\.?){2,}s?\z/
    US_STATES = %w[AL AK AZ AR CA CO CT DE FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND
                   OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY DC].freeze
    CA_PROVINCES = %w[AB BC MB NB NL NS ON PE QC SK].freeze

    # What comes before a two-letter code, and between a city and what it belongs to: "Austin, TX", "Berlin (DE)".
    BEFORE_CODE = [",", "("].freeze
    # What comes between a region and the countries that are meant: "Asia (Japan)", "APAC - Japan".
    BEFORE_DETAILS = ["(", "-", "–", ":"].freeze

    # A place among the words of a text. after is the index of the word that follows it.
    Hit = Struct.new(:place, :start, :after)

    module_function

    # codes allows country codes, as in "Berlin (DE)". Only location fields are safe for that: elsewhere "IT" and "AI"
    # are no countries.
    def in(text, codes: false)
      tokens = tokenize(text)
      found = []
      index = 0
      while index < tokens.size
        place, length = match(tokens, index) || code(tokens, index, codes)
        length ||= 1
        found << Hit.new(place, index, index + length) if place
        index += length
      end
      settle(found, tokens)
    end

    # Countries named by their people: "Canadian residents".
    def people(text)
      @people ||= Data.rows("people").to_h { |name, code| [name, code] }
      text.scan(/\p{Lu}\p{L}+/).filter_map { |word| Place.new(word, [@people[word]], [], :country) if @people.key?(word) }
    end

    # A quick check that skips most sentences: does any capitalised word start a place name?
    def mentioned?(text)
      text.scan(/\p{Lu}[\p{L}\p{M}.'’]*/).any? { |word| lengths.key?(Text.fold(word)) } || people(text).any?
    end

    # Every country in the places, as two sets: surely covered and sometimes covered.
    def codes(places)
      sure = places.flat_map(&:codes).to_set
      [sure, places.flat_map(&:maybe).to_set - sure]
    end

    # :yes, :maybe or :no for one country.
    def answer(places, country)
      sure, sometimes = codes(places)
      return :yes if sure.include?(country.code)

      sometimes.include?(country.code) ? :maybe : :no
    end

    # Does one of the places name the country itself, or somewhere inside it?
    def named?(places, country) = places.any? { |place| place.kind != :region && place.codes == [country.code] }

    def tokenize(text)
      text.to_s.gsub(/(?<=\p{L})[-‑–](?=\p{L})/, " ").scan(WORD).map { |word| word.length > 1 ? word.delete_suffix(".") : word }
    end

    def match(tokens, index)
      return unless tokens[index].match?(/\A\p{Lu}/)

      longest = lengths.fetch(Text.fold(tokens[index]), 0)
      [longest, tokens.size - index].min.downto(1) do |length|
        words = tokens[index, length]
        next unless words.last.match?(/[\p{L}\p{N}]/)

        entry = names[Text.fold(words.join(" "))]
        next unless entry
        next if entry.acronym && !words.first.match?(ACRONYM)

        return [Place.new(words.join(" "), entry.codes, entry.maybe, entry.kind), length]
      end
      nil
    end

    # Two-letter codes count only after a comma or a bracket.
    def code(tokens, index, countries)
      word = tokens[index]
      return unless word.match?(/\A[A-Z]{2}\z/) && index.positive? && BEFORE_CODE.include?(tokens[index - 1])

      codes = [state_codes(word), (countries ? country_codes(word) : [])]
      codes = codes.reverse if tokens[index - 1] == "("
      [Place.new(word, codes.reduce(:|), [], :code), 1] if codes.any?(&:any?)
    end

    def state_codes(word) = [("US" if US_STATES.include?(word)), ("CA" if CA_PROVINCES.include?(word))].compact
    def country_codes(word) = Country[word] ? [word] : []

    # Decides what the names mean that exist more than once.
    def settle(hits, tokens)
      hits.each_cons(2) do |city, after|
        next unless city.place.kind == :city && after.start == city.after + 1 && BEFORE_CODE.include?(tokens[city.after])

        agree(city.place, after.place, brackets: tokens[city.after] == "(")
      end
      go_with_the_rest(hits.reject { |hit| hit.place.kind == :region && narrowed?(hit, hits, tokens) }.map(&:place))
    end

    # The place after a city says which one it is: "London, Ontario", "Paris, TX".
    def agree(city, after, brackets:)
      shared = city.codes & after.codes
      if shared.any?
        city.codes = shared
        after.codes = shared if after.kind == :code
      elsif after.kind == :code && brackets
        after.codes = city.codes
      elsif %i[state code].include?(after.kind)
        city.codes = after.codes = after.codes.first(1)
      end
    end

    # Names that are still unclear mean the same country as their neighbours ("Florida; Georgia; Texas"), or else the
    # biggest place with that name.
    def go_with_the_rest(places)
      clear = places.select { |place| place.codes.one? }.flat_map(&:codes)
      places.each do |place|
        next if place.kind == :region || place.codes.one?

        shared = place.codes & clear
        place.codes = shared.any? ? shared : place.codes.first(1)
      end
    end

    # "Asia (Japan, Singapore)" and "APAC - Japan" mean just those countries. "Africa (incl. Morocco)" still means Africa.
    def narrowed?(region, hits, tokens)
      mark = region.after
      return false unless BEFORE_DETAILS.include?(tokens[mark]) && tokens[mark + 1]&.match?(/\A\p{Lu}/)

      close = mark + (tokens[mark] == "(" ? tokens[mark..].index(")") || tokens.size : 2)
      inside = hits.select { |hit| hit.start > mark && hit.start < close }.map(&:place)
      whole = region.place.codes + region.place.maybe
      inside.any? && inside.all? { |place| place.kind != :region && (place.codes - whole).empty? }
    end

    Entry = Struct.new(:codes, :maybe, :kind, :acronym)

    def names
      @names ||= {}.tap do |names|
        Data.rows("cities").each { |name, codes| add(names, name, codes.split(","), [], :city) }
        Country.all.each_value { |country| add(names, country.name, [country.code], [], :country) }
        Data.rows("aliases").each { |name, codes, kind| add(names, name, codes.split(","), [], kind.to_sym) }
        regions.each { |labels, codes, maybe| labels.each { |label| add(names, label, codes, maybe, :region) } }
      end
    end

    def add(names, name, codes, maybe, kind)
      names[Text.fold(tokenize(name).join(" "))] = Entry.new(codes, maybe, kind, name.match?(/\A[A-Z]{2,4}\z/))
    end

    # First word of every name => words in the longest name that starts with it.
    def lengths
      @lengths ||= names.each_key.with_object({}) do |name, lengths|
        words = name.split
        lengths[words.first] = [lengths[words.first] || 0, words.size].max
      end
    end

    def regions
      sure = {}
      Data.rows("regions").map do |key, labels, codes, maybe|
        sure[key] = expand(codes, sure)
        [labels.split(", "), sure[key], expand(maybe, sure) - sure[key]]
      end
    end

    def expand(list, regions)
      list.split.flat_map { |item| item.start_with?("@") ? regions.fetch(item.delete_prefix("@")) : [item] }.uniq
    end
  end
end
