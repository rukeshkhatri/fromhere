require_relative "fromhere/version"
require_relative "fromhere/judge"
require_relative "fromhere/link"
require_relative "fromhere/sweep"

# Says whether a remote job is really open to people in one country.
#
#   verdict = Fromhere.check("https://jobs.lever.co/acme/...", Fromhere::Country.find("Nepal"))
#   verdict.answer               # => :yes, :no or :maybe
#   verdict.reasons.first.quote  # => "You must be based in the United States."
module Fromhere
  def self.check(url, country, http: HTTP.new)
    found = Link.new(url, http).find
    raise Error, "that's a whole hiring page, not one job" unless found.id

    Judge.new(found.source.job(found.id), country).verdict
  end
end
