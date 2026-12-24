module Fromhere
  module Rules
    # Reads the location field: "Remote - Germany", "Hybrid in London; Remote (UK)", "Home based - Worldwide".
    # A field that names no place ("Remote") is no evidence, but then the title may name one.
    class Location
      WORLDWIDE = /\b(?:world ?-?wide|any ?where|global(?:ly)?|international|(?:any|all) (?:country|countries|locations?)|everywhere)\b/i
      # Between separate places, but not inside "Remote (US or Canada)".
      REMOTE = /\A(?:fully |100% )?remote\z/i
      SEPARATOR = %r{(?:\s*[;|\n]\s*|\s+/\s+|\s+or\s+)(?![^()]*\))}i

      CLOCK = /\btime ?zones?\b|\b(?:UTC|GMT)\b/i

      # The best part of a field counts: any of the places will do.
      ANSWERS = %i[yes maybe no].freeze
      MODES = [:remote, nil, :office].freeze

      Part = Struct.new(:text, :places, :mode, :answer, :named) do
        def everywhere? = places.empty? && text.match?(WORLDWIDE)
        def place? = places.any? || everywhere?
        # "Chicago" or "Chicago, United States", but not "United States".
        def city? = places.any?(&:local?) && places.flat_map(&:codes).uniq.one?
      end

      attr_reader :reason, :mode

      def initialize(job, country)
        @job = job
        @country = country
        fields = split(job.locations || [])
        @job_mode = fields.any? { |text| text.match?(REMOTE) } ? :remote : Workplace.of_job(job)
        @parts = read(fields, codes: true)
        @parts = read(split([job.title])).select { |part| part.places.any? } if @parts.none?(&:place?)
        decide
      end

      # The countries in the field, none when it says "worldwide".
      def codes = @parts.any?(&:everywhere?) ? [] : @parts.flat_map(&:places).flat_map(&:codes).uniq

      # Only a city, and nothing anywhere about working from home.
      def city? = @best&.city? || false

      # "Remote - UK" says where people working from home can be. "London" may be no more than the office.
      def exact? = @parts.any? { |part| part.place? && Workplace.of(part.text) == :remote }

      # A title such as "Account Executive (Japan)" on a job for all of Asia.
      def title_doubt
        return unless @reason&.yes? && @reason.from == :location

        places = Places.in(@job.title.to_s)
        return if places.empty? || Places.codes(places).any? { |codes| codes.include?(@country.code) }

        Reason.new(answer: :maybe, from: :title, about: :home, quote: @job.title)
      end

      # "Remote or London" doesn't say where people working from home can be.
      def office_hint
        Reason.new(answer: :hint, from: :location, about: :home, quote: @job.locations.join("; ")) if @reason.nil? && @best
      end

      # Worth a look when the post says no more than "Remote".
      def filed_hint
        places = Places.in(@job.filed)
        return if @reason || places.empty? || Places.answer(places, @country) == :yes

        Reason.new(answer: :hint, from: :location, about: :filed, quote: @job.filed)
      end

      private

      def split(fields) = fields.flat_map { |field| field.to_s.split(SEPARATOR) }.map(&:strip).reject(&:empty?)

      def read(texts, codes: false)
        texts.map do |text|
          # Places are only found by their capital letters, and some fields say "remote, us".
          part = Part.new(text, Places.in(text.match?(/\p{Lu}/) ? text : text.upcase, codes: codes))
          part.mode = Workplace.of(text) || (part.everywhere? ? :remote : @job_mode)
          part.answer = part.everywhere? ? :yes : Places.answer(part.places, @country)
          part.named = Places.named?(part.places, @country)
          # "Europe and Americas time zones (UTC-5 to UTC+3)"
          part.answer, _, part.named = Limit.decide(text, [text], @country, true) if text.match?(CLOCK) && part.place?
          part
        end
      end

      def decide
        parts = @parts.select(&:place?)
        @best = parts.min_by { |part| [ANSWERS.index(part.answer), MODES.index(part.mode)] }
        @mode = @best ? @best.mode : @job_mode
        return if @best.nil? || (@best.answer == :no && remote_or_office?(parts))

        quote = @best.answer == :no ? parts.map(&:text).join("; ") : @best.text
        from = @job.locations&.any? { |field| field.include?(@best.text) } ? :location : :title
        @reason = Reason.new(answer: @best.answer, from: from, about: :home, quote: quote, named: @best.named)
      end

      def remote_or_office?(places)
        !exact? && places.all?(&:city?) && @parts.any? { |part| part.text.match?(REMOTE) }
      end
    end
  end
end
