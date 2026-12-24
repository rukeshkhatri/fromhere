require_relative "text"
require_relative "limit"
require_relative "exclusion"
require_relative "reason"
require_relative "rules/post"
require_relative "rules/form"
require_relative "rules/workplace"
require_relative "rules/location"

module Fromhere
  # answer is :yes, :no or :maybe. reasons are the lines that decided it (none when the post never says), hints are
  # other lines worth reading.
  Verdict = Struct.new(:job, :country, :answer, :reasons, :hints, keyword_init: true)

  # Weighs what the location field, the post and the form say about one country. The narrowest limit wins: a job that is
  # "Remote, worldwide" with a form that asks "Are you based in the US?" is a no.
  class Judge
    # "Open to candidates in Europe" can outweigh a location field. "You must be based in Europe" goes with a narrower one.
    INVITES = /\A[^:]{0,20}\blocation\b[^:]{0,20}:|\b(?:open|can be|anywhere|welcome|interested|consider\w*|candidates|applica\w+)\b/i

    def initialize(job, country)
      @job = job
      @country = country
      @place = Rules::Location.new(job, country)
      lines = Rules::Form.new(job, country).reasons + Rules::Post.new(job, country).reasons
      hints, lines = lines.partition(&:hint?)
      @anywhere, @limits = lines.partition { |line| line.about == :anywhere }
      @hints = [@place.office_hint, @place.filed_hint, *hints].compact
    end

    def verdict
      answer, reasons = from_home(*weigh)
      Verdict.new(job: @job, country: @country, answer: answer, reasons: reasons.first(3), hints: @hints.first(3))
    end

    private

    def weigh
      excluded = @limits.select { |line| line.about == :excluded }
      return [:no, excluded] if excluded.any?

      against = @limits.select(&:no?)
      return without_limits_against if against.empty?

      # One line lets the country in and another shuts it out.
      inside = @limits.select { |line| !line.no? && line.about == :home }
      inside << @place.reason if @place.reason && !@place.reason.no? && (@place.reason.named || against.all? { |line| out_of_place?(line) })
      inside.any? ? [:maybe, [inside.first, against.first]] : [:no, against]
    end

    # "Are you based in the US?" on the form of a job in Asia: the same form for every job of the company.
    def out_of_place?(line)
      asked = Places.in(line.quote).flat_map(&:codes)
      asked.any? && @place.codes.any? && !asked.intersect?(@place.codes)
    end

    def without_limits_against
      return [:maybe, [(@place.reason if @place.reason&.yes?), *doubts].compact] if doubts.any?

      yes = @limits.select(&:yes?)
      case @place.reason&.answer
      when :yes then [:yes, [@place.reason, *yes]]
      when :maybe then [yes.any?(&:named) ? :yes : :maybe, [@place.reason, *yes]]
      when :no then beyond_the_field(yes)
      else yes.any? || @anywhere.any? ? [:yes, yes + @anywhere] : [:maybe, []]
      end
    end

    # "Some countries in South America", "only in Texas", a title with "(Japan)" in it. A line that names the country
    # settles doubts about a region.
    def doubts
      lines = [@place.title_doubt, *@limits.select(&:maybe?)].compact
      settled = [@place.reason, *@limits].compact.any? { |line| line.yes? && line.named }
      settled ? lines.reject { |line| line.about == :home } : lines
    end

    # The location field leaves the country out. Inviting people from there outweighs that.
    def beyond_the_field(yes)
      wider = @place.mode == :remote ? yes.reject { |line| line.about == :permit } : []
      return [:no, [@place.reason]] if wider.empty?

      invites = wider.select { |line| invites?(line) }
      invites.any? ? [:yes, [*invites, @place.reason]] : [:maybe, [wider.first, @place.reason]]
    end

    def invites?(line)
      return !@place.exact? if line.from == :form

      %i[home zone].include?(line.about) && (line.named || line.quote.match?(INVITES))
    end

    # A job in the right country is still no use from home unless it's remote.
    def from_home(answer, reasons)
      return [answer, reasons] if answer == :no || @place.mode == :remote || @place.reason.nil?
      return [:no, [workplace(:no, :office)]] if @place.mode == :office
      return [:no, [workplace(:no, :not_remote)]] if @place.city?

      [:maybe, [workplace(:maybe, :not_remote), *reasons.reject { |line| line.equal?(@place.reason) }]]
    end

    def workplace(answer, about)
      Reason.new(answer: answer, from: @place.reason.from, about: about, quote: @place.reason.quote, named: @place.reason.named)
    end
  end
end
