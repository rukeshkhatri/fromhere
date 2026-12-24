module Fromhere
  module Rules
    # Tells a job done from home from a job at an office. Every method answers :remote, :office or nil (not said).
    module Workplace
      # In a location field.
      HOME = /\b(?:remote(?:ly)?|home[- ]?based|work from home|wfh|distributed|telecommut\w+|virtual)\b/i
      OFFICE = /\b(?:hybrid|on-?site|in[- ]office|in[- ]person|office[- ]based)\b/i

      # In the post, one sentence at a time.
      REMOTE_JOB = Regexp.union(
        /\b(?:this|the|our) (?:\w+ )?(?:role|position|job|opportunity)s? (?:is|are|will be) (?:\w+ ){0,2}(?:remote|distributed|home[- ]based)\b/i,
        /\bthis is an? (?:[\w-]+ ){0,3}remote\b/i,
        /\ball (?:of )?(?:our )?(?:roles|positions|jobs|employees|team members) (?:are|work) (?:\w+ )?remote(?:ly)?\b/i,
        /\b(?:fully|100%|completely|entirely|permanently|all)[- ]remote(?! teams?\b)\b/i,
        /\bremote[- ]first\b/i,
        /\b(?:this|a|an|the) (?:\w+ )?remote (?:role|position|job|opportunity|contract)\b/i,
        /\bwork(?:ing|s)? (?:\w+ )?remotely (?:from|in|within|and)\b/i,
        /\bhome[- ]based\b|\bwork(?:ing)? from anywhere\b/i,
        /\boffer remote work\w*\b/i
      )
      NOT_REMOTE_JOB = /\b(?:if|weeks?|days?|\w+days|interviews?|experience|option to)\b/i

      # These settle it, whatever else the post says.
      SURELY_REMOTE = Regexp.union(
        # Location: Berlin or remote. Remote, Germany.
        /\A[^:]{0,20}\blocation\b[^:]{0,20}:.{0,40}\bremote\b/i,
        /\Aremote\b.{0,60}\z/i,
        /\bthis is an? (?:(?!hybrid)[\w-]+ ){0,2}remote #{Post::ROLE}\b/i,
        # This role can be fully remote, or based in our Berlin office.
        /\b(?:can|may|could)\b.{0,15}\bbe (?:\w+ )?remote\b/i,
        /\bopen to (?:\w+ )?(?:remote|distributed) work\w*/i,
        /\bremote or (?:hybrid|office|on-?site|in[- ])/i,
        /\b(?:office|headquarters|HQ|hybrid|on-?site|in[- ]person)\b.{0,50}\bor (?:fully )?remote\b/i
      )

      OFFICE_JOB = Regexp.union(
        /\bnot (?:an? )?(?:\w+ )?remote(?!-)\b/i,
        /\b(?:hybrid|on-?site|in[- ]office|in[- ]person|office-(?:based|centric)) (?:\w+ )?(?:role|position|job|schedule|work\w*|policy|model|setup|environment|attendance|expectation)\b/i,
        /\b(?:role|position|job) (?:is|will be|requires being) (?:\w+ ){0,2}(?:hybrid|on-?site|in[- ]office|in[- ]person|office[- ]based)\b/i,
        /\b(?:days?|times|x)\b.{0,6}\bweek\b.{0,60}\b(?:office|HQ|headquarters|on-?site|in[- ]person)\b/i,
        /\b(?:office|HQ|headquarters|on-?site|in[- ]person)\b.{0,60}\b(?:days?|times|x)\b.{0,6}\bweek\b/i,
        /\bdays? in (?:the|our) (?:\w+ )?office\b/i,
        /\bin (?:the|our) office (?:on )?(?:mon|tues|wednes|thurs|fri)/i,
        /\bbased (?:in|at|out of) (?:the|our)\b.{0,60}\b(?:office|headquarters|HQ|studio)\b/i,
        /\bcommut(?:ing|able) distance\b/i
      )
      NOT_OFFICE_JOB = /\b(?:quarterly|annual\w*|yearly|a year|off-?sites?|retreats?|sessions?|events?|onboarding|optional)\b/i

      WORTH_READING = /remote|home|anywhere|distributed|hybrid|office|site|person|commut|HQ|headquarters/i

      module_function

      # Of one location, such as "Hybrid - London".
      def of(location)
        return :remote if location.match?(HOME)

        :office if location.match?(OFFICE)
      end

      # Of the whole job, for locations that don't say. An office wins over talk of remote work, which is often a perk.
      def of_job(job)
        return { "remote" => :remote, "hybrid" => :office, "onsite" => :office }[job.workplace] if job.workplace

        asked = (job.questions || []).select(&:required).map(&:label)
        lines = [job.title.to_s, *job.sentences, *asked].grep(WORTH_READING)
        return :remote if lines.any? { |line| line.match?(SURELY_REMOTE) }
        return :office if lines.any? { |line| line.match?(OFFICE_JOB) && !line.match?(NOT_OFFICE_JOB) }

        :remote if lines.any? { |line| line.match?(REMOTE_JOB) && !line.match?(NOT_REMOTE_JOB) }
      end
    end
  end
end
