module Fromhere
  module Rules
    # Reads the required questions of the application form, where employers often put the limit the post leaves out.
    class Form
      IGNORE = /\A\W*(?:if|when)\b|\bonly\sif\b|(?:will not|won.t) be used|not (?:affect|influence)|\btravel\b|export.control|privacy|government entity|
                \bU\.?S\.?\s(?:person|taxpayer)\b/xi
      SPONSOR = /\b(?:require|need|require any)\b.{0,90}\b(?:visa|sponsor\w*|immigration|work permit)\b/i
      CLEARANCE = /\b(?:eligible|able|hold|have|obtain)\b.{0,60}\b(?<where>.{4,40})\bsecurity clearance\b/i
      ASKS = [
        # Do you live in Canada? Are you based in Europe?
        /\b(?:you|your|I)\b.{0,60}?\b#{Post::LIVES}\b.{0,60}?\b(?:#{Post::IN})\b#{Post::PLACE}/i,
        # Are you able to work from our Lisbon office? Are you willing to relocate to Vienna?
        /\b(?:able|willing|open|agree|comfortable|commit)\b.{0,40}?\b(?:work\w*|be|being|stay|relocat\w+|come|hybrid)\b.{0,60}?\b(?:in|from|at|to|near|of|on)\b#{Post::PLACE}/i,
        # Which Indian state do you live in?
        /\bwhich\b(?<where>.{2,40}?)\b(?:state|province|region|city)\b.{0,60}\b(?:live|reside|located|based)\b/i
      ].freeze
      PERMIT = [
        *Post::PERMIT,
        # Can you legally work in the US? Are you a citizen of Australia?
        /\blegally work in\b#{Post::PLACE}/i,
        /\bcitizen(?:ship)?\b.{0,40}?\b(?:of|in)\b#{Post::PLACE}/i,
        CLEARANCE
      ].freeze
      # "Do you live in one of the countries listed in the job post?"
      SOMEWHERE = /\b(?:based|located|resid\w+|live)\b.*\b(?:employ you|one of the|listed|eligible|approved|following)\b/i
      LIST = /\b(?:countr\w+|states?|locat\w+|based|resid\w+|live|region)\b/i
      OTHER = /\b(?:other|elsewhere|outside|international|none of|not listed|rest of)\b/i
      CLOCK = /\b(?:UTC|GMT)\s?[+\-−–±]/
      # A list this long is a plain country picker.
      EVERY_COUNTRY = 90

      def initialize(job, country)
        @questions = (job.questions || []).select(&:required)
        @country = country
      end

      def reasons
        @reasons ||= either(@questions.filter_map { |question| read(question) }.uniq(&:quote))
      end

      private

      # A form that asks about permits for the US and also for Canada is fine with one of them.
      def either(reasons)
        permits = reasons.select { |reason| reason.about == :permit }
        permits.any? { |permit| permit.yes? && permit.named } ? reasons - permits.select(&:no?) : reasons
      end

      def read(question)
        label = question.label.gsub(/\s+/, " ").strip
        return if label.match?(IGNORE)

        Text.sentences(label).each do |sentence|
          found = asked(sentence)
          return Reason.new(from: :form, quote: label.length > 140 ? sentence : label, **found.to_h) if found
        end
        # The countries in "Do you need a visa? No / Yes, UK Skilled Worker" are no list of places to live.
        return if label.match?(SPONSOR)

        list(label, question.options || []) || (hint(:home, label) if label.match?(SOMEWHERE))
      end

      def hint(about, quote) = Reason.new(answer: :hint, from: :form, about: about, quote: quote)

      def asked(sentence)
        return (Finding.new(answer: :hint, about: :sponsor) if Places.in(sentence).any?) if sentence.match?(SPONSOR)
        return Exclusion.weigh(sentence, @country) if Exclusion.in?(sentence)

        home = Limit.weigh(sentence, matches([*ASKS, *Post::HOME], sentence), @country, whole: true)
        return home if home

        permit = Limit.weigh(sentence, matches(PERMIT, sentence), @country, whole: true)
        permit&.about = :permit
        permit
      end

      def matches(rules, sentence) = rules.filter_map { |rule| rule.match(sentence) }

      # "Which country do you live in?" with a few countries to choose from.
      def list(label, options)
        return unless label.match?(LIST) && options.grep(CLOCK).size < 3

        places = options.map { |option| Places.in(option) }
        return if places.count(&:any?) < 3 || Places.codes(places.flatten).first.size >= EVERY_COUNTRY

        case answer = Places.answer(places.flatten, @country)
        when :yes then hint(:listed, label) if places.flatten.any? { |place| place.kind == :country && place.codes == [@country.code] }
        else not_listed(label, options, answer)
        end
      end

      def not_listed(label, options, answer)
        answer = :hint if options.any? { |option| option.match?(OTHER) } && !label.match?(/\bonly\b/i)
        question = label.length > 80 ? Text.sentences(label).last : label
        choices = "#{options.first(6).join(' / ')}#{' / …' if options.size > 6}"
        Reason.new(answer: answer, from: :form, about: :home, quote: "#{question} #{choices}")
      end
    end
  end
end
