module Fromhere
  module Rules
    # Reads the sentences of the post that say where people can live or must be allowed to work.
    class Post
      # Sentences that name places for other reasons.
      SKIP = /\b(?:salar\w+|compensation|pay\s(?:ranges?|bands?|scale|transparency)|base\spay|wages?|OTE|ranges|(?:cash|hiring|pay)\srange|
                   benefits|perks|privacy|CCPA|GDPR|equal\s(?:employment\s)?opportunity|discriminat\w+|accommodations?|e-?verify|
                   verify\s(?:your\s|their\s)?(?:identity|eligibility)|not\sa\sremote)\b/xi
      # "For candidates in California, ..." talks about some applicants, not all of them.
      CONDITIONAL = /\A(?:if|when|unless|should\syou|in\scompliance|applicants\sfor\semployment\sin)\b|
                     \A(?:for|to)\s(?!(?:this|the|our)\b|create\b)|
                     \bwho\s(?:live|reside|are\s(?:based|located))\swithin\s\d+\s?(?:mi|km|kilomet)/xi

      # "Based in Europe, ideally Berlin": the first part is a limit, the second is a wish.
      WISH = /\b(?:prefer\w*|ideal(?:ly)?|nice to have|a plus|a bonus|desirable|not required)\b/i
      WISH_CLAUSE = /\s*[,;(–-]\s*(?:with |and |but )?[^,;()]*\b(?:prefer\w*|ideally|a plus)\b[^,;()]*\)?/i

      # An office that people working from home don't need: "remote, or based in our Oslo office".
      OFFICE_CLAUSE = /(?:(?<=remote|remotely),?\s+or\b|,?\s*\bwith\s(?:the|an)\soption\s(?:to|of)\b)[^.;]*?\boffices?\b[^.;,]*/i

      # Words between "must be" and "in Spain" that mean the sentence is about someone else.
      OTHERS = /\b(?:with|teams?|customers?|clients?|colleagues|stakeholders?|partners?|reports?|travel\w*|experience|knowledge|since|because)\b/i
      GAP = /(?:(?!#{OTHERS}).){0,80}?/i
      NEAR = /(?:(?!#{OTHERS}).){0,40}?/i
      LIVES = %r{(?:based|located|situated|resid\w+|domiciled|living|live(?=\s?(?:in|within|near|on|at|and|or|/)))}i
      IN = /(?:with)?in|from|near|across|throughout|on|at|of/i
      ROLE = /(?:role|position|job|opportunity|opening|contract|vacancy|internship)/i
      PEOPLE = /(?:candidates?|applicants?|applications?|people|individuals|someone|anyone|those|residents|recruiters)/i
      PLACE = /(?<where>.+)/

      # "Based in Oslo, Acme is ..." is about the company.
      COMPANY = /.*(?:\b(?:we|our|company|founded|headquartered|startup)\b|,\s[\p{L}.]+\s(?:is|was|has|helps|builds|provides|offers)\b)/i

      # Where people must live. Each line works on its own; the comment above it shows what it is for.
      HOME = [
        # You must be based in Spain. This role requires you to live within the EU.
        /\b(?:must|should|needs?|needed|required?|requires|have to|has to)\b#{GAP}\b#{LIVES}\b#{NEAR}\b(?:#{IN})\b#{PLACE}/i,
        # This role is based in Berlin. The position is open to people in Kenya.
        /\b#{ROLE}\b#{GAP}\b(?:#{LIVES}|remote(?:ly)?|hybrid|on-?site|open|available|filled|performed|home-based|office-based)\b#{NEAR}\b(?:#{IN}|to)\b#{PLACE}/i,
        # A remote role within the UK.
        /\bremote #{ROLE}\b.{0,10}\b(?:in|within|across|from)\b#{PLACE}/i,
        # We work fully remotely in Japan.
        /\bwork(?:ing)? (?:\w+ )?remote(?:ly)? (?:in|within|from|across)\b#{PLACE}/i,
        # Open to candidates in Canada.
        /\bopen(?:ing)? (?:only )?to\b#{GAP}(?:#{PEOPLE}|remote|distributed)#{PLACE}/i,
        # Candidates from all over Kenya are welcome.
        /\b#{PEOPLE} (?:based |located |living |residing )?(?:#{IN})\b(?<where>.{2,80}?)\b(?:are |is )?(?:welcome|encouraged|eligible|considered)\b/i,
        # Only open to US residents.
        /\b(?:open|available|limited|restricted|exclusively) (?:only )?(?:to|for|in)\b(?<where>.{0,60}\b#{PEOPLE}\b.*)/i,
        # We're looking for someone in Portugal. We prefer candidates in Portugal (which only counts as a wish).
        /\b(?:consider(?:ing)?|welcom(?:e|ing)|accept(?:ing)?|interested in|looking for|seeking|need|opportunity for|prefer)\b#{GAP}\b#{PEOPLE}\b#{NEAR}\b(?:#{IN})\b#{PLACE}/i,
        # We're hiring a manager based in France.
        /\b(?:looking for|seeking|hiring)\b#{GAP}\b(?:based|located) (?:in|within|near)\b#{PLACE}/i,
        # We can only hire in the Netherlands.
        /\b(?:only|currently|able to|can|are|we)\b.{0,20}?\bhir(?:e|ing)\b#{GAP}\b(?:in|within|from|across)\b(?!\s+(?:every|all)\b)#{PLACE}/i,
        # Location: Mexico.
        /\A(?:job |role |work |primary |remote )?(?:locations?|based|located|region)\b[^:]{0,20}(?::|\s[-–])\s*#{PLACE}/i,
        # Based in Mexico.
        /\A(?:currently |physically )?#{LIVES} (?:\w+ )?(?:in|within|near|on)\b(?!#{COMPANY})#{PLACE}/i,
        # Anywhere in Mexico.
        /\b(?:anywhere|any location) (?:in|within|across) (?!the world\b)#{PLACE}/i,
        # Residence in Norway is required.
        /\b(?:residen(?:ce|cy)|live)\b.{0,30}\b(?:in|within)\b(?<where>.+?)\b(?:required|only)\b/i
      ].freeze
      # Lines with nothing but places in them.
      LINES = [
        # US only. EU residents only.
        /\A(?<where>.{2,40}?)[\s-]*(?:based|residents?|candidates?|applicants?|region|citizens?)?\s*only\b/i,
        # Remote, Mexico.
        /\A(?:fully |100% )?remote\b[\s,:|(–-]*(?:in|within|from|across|anywhere in|only|hiring in)?\b(?<where>.{2,})\z/i
      ].freeze

      # Where people must be allowed to work.
      PERMIT = [
        /\b(?:authori[sz]\w*|eligib\w+|permitted|entitled|legally able|(?:legal |full )?(?:working )?rights?|permission)\b.{0,40}?\b(?:work\w*|employment)\b.{0,60}?\b(?:in|within)\b#{PLACE}/i,
        /\bwork(?:ing)? (?:authori[sz]ation|permit|rights?|visa)\b.{0,25}\b(?:in|for)\b#{PLACE}/i,
        /\b(?:valid|existing|current|permanent)\b(?<where>.{1,25}?)\bwork (?:authori[sz]ation|permit|rights?)\b/i
      ].freeze
      CITIZEN = /\b(?:must|required?|need|only|restricted|exclusively)\b.{0,60}?\b(?<who>(?:\p{Lu}[\p{L}.]*\s){1,2})
                 (?:citizen\w*|persons?|nationals?|(?:permanent\s)?residents?)\b/x

      HIRES = /\b(?:we|we're|we’re|currently|team)\b.{0,30}?\bhir(?:e|es|ing)\b.{0,25}?/i
      EVERYWHERE = /\b(?:globally|world-?wide|anywhere(?!\s(?:in|within|across)\s(?!the\sworld))|all\sover\sthe\sworld|around\sthe\sworld|
                       across\sthe\sglobe|(?:any|every|all)\s(?:country|countries|locations?|time\s?zones?))\b/xi
      ANYWHERE = [
        /#{HIRES}#{EVERYWHERE}/i,
        /\b(?:#{ROLE}|roles|opportunities|positions|candidates?|applicants?)\b#{GAP}#{EVERYWHERE}/i,
        /\b(?:globally remote|remote globally|remote[\s,(–-]+(?:world-?wide|anywhere|global)|work from anywhere|location[- ](?:independent|agnostic))\b/i
      ].freeze
      # Perks and product talk: "work from anywhere for 4 weeks", "we help companies hire anywhere".
      NOT_ANYWHERE = /\b(?:weeks?|days?|months?|per\syear|a\syear|compan(?:y|ies)|customers?|clients?|businesses|helping|platform|products?|offices?|
                          talent|managing|teams|used\sby|impact)\b/xi

      HOURS_ZONE = /#{Limit::HOURS}.*#{TimeZones::ZONE}|#{TimeZones::ZONE}.*#{Limit::HOURS}/

      # "... from the following countries:" continues on the next lines.
      LIST_AHEAD = /\b(?:following|these|below)\b.{0,60}\b(?:locations?|countries|states|regions?|cities|areas|provinces)\b[^.:]{0,40}[.:]?\z/i
      # A heading with the answer on the next line.
      HEADING = /\A(?:job |work |hiring |eligible )?(?:locations?|regions?|countries)\s*:?\z/i

      def initialize(job, country)
        @country = country
        @sentences = join_lists(job.sentences).reject { |sentence| sentence.length > 700 }
      end

      def reasons
        @reasons ||= @sentences.flat_map { |sentence| read(sentence) }.uniq { |reason| [reason.answer, reason.quote] }
      end

      private

      def join_lists(sentences)
        sentences.each_with_object([]) do |sentence, joined|
          before = joined.last
          if before&.match?(HEADING)
            joined[-1] = "#{before.delete_suffix(':').strip}: #{sentence}"
          elsif before && continues?(before, sentence)
            joined[-1] = "#{before.sub(/[.:,]\z/, before.match?(LIST_AHEAD) ? ':' : ',')} #{sentence}"
          else
            joined << sentence
          end
        end
      end

      def continues?(before, sentence)
        sentence.length < 200 && before.length < 600 && Places.mentioned?(sentence) && only_places?(sentence) &&
          (before.match?(LIST_AHEAD) || only_places?(before))
      end

      def read(sentence)
        return [] unless sentence.match?(EVERYWHERE) || sentence.match?(TimeZones::ZONE) || Places.mentioned?(sentence)
        return [] if sentence.match?(SKIP) || sentence.match?(CONDITIONAL)

        findings(sentence).map { |finding| Reason.new(from: :post, quote: sentence, **finding.to_h) }
      end

      def findings(sentence)
        sentence = sentence.sub(OFFICE_CLAUSE, "")
        core = sentence.gsub(WISH_CLAUSE, "")
        return [Exclusion.weigh(core, @country)].compact if Exclusion.in?(core)

        found = limit(core) || anywhere(core)
        wish = found ? wish?(core) : core != sentence
        found ||= limit(sentence) if wish
        found = Finding.new(answer: :hint, about: :wish, near: found.near) if found && wish
        [found, (Finding.new(answer: :hint, about: :hours) if sentence.match?(HOURS_ZONE))].compact
      end

      # The label in "Location Preference: Spain" is no wish.
      def wish?(sentence) = sentence.sub(/\A(?:[^:]{0,30}:|location\b.{0,15}\s[-–]\s)/i, "").match?(WISH)

      def limit(sentence)
        lines = matches(LINES, sentence).select { |match| only_places?(match[:where]) }
        Limit.weigh(sentence, matches(HOME, sentence) + lines, @country) || citizens(sentence) || permit(sentence)
      end

      def citizens(sentence)
        match = CITIZEN.match(sentence) or return
        people = Places.in(match[:who]) + Places.people(match[:who])
        return if people.empty?

        Finding.new(answer: Places.answer(people, @country), about: :permit, named: Places.named?(people, @country), near: match[0])
      end

      def permit(sentence)
        found = Limit.weigh(sentence, matches(PERMIT, sentence), @country)
        found.about = :permit if found&.about == :home
        found
      end

      def matches(rules, sentence) = rules.filter_map { |rule| rule.match(sentence) }

      # Nothing but place names and the words between them.
      def only_places?(text)
        places = Places.in(text)
        rest = places.reduce(text) { |left, place| left.sub(place.text, "") }.gsub(/\([^)]*\)/, "")
        places.any? && (rest.downcase.scan(/\p{L}+/) - %w[and or the remote in region hiring]).empty?
      end

      def anywhere(sentence)
        match = matches(ANYWHERE, sentence).first
        Finding.new(answer: :yes, about: :anywhere, near: match[0]) if match && !sentence.match?(NOT_ANYWHERE)
      end
    end
  end
end
