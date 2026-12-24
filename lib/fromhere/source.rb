require_relative "country"
require_relative "http"
require_relative "job"
require_relative "text"

module Fromhere
  # A company's jobs on one hiring system. Each subclass knows one system:
  #
  #   locate(url)    [the company's name on that system, the job's id or nil for the whole hiring page], or nil
  #   jobs           every open job, usually without the form questions and sometimes without the text
  #   job(id)        one job with everything
  class Source
    def self.label = name.split("::").last

    attr_reader :board, :http

    def initialize(board, http = HTTP.new)
      @board = board
      @http = http
    end

    # A job from the list, with what the list left out.
    def complete(job) = job(job.id)

    private

    # nil when the form can't be read: the post itself is still worth judging.
    def try_questions(id)
      questions(id)
    rescue Error, *SURPRISES
      nil
    end

    def address(*parts) = parts.map(&:to_s).reject(&:empty?).uniq.join(", ")
  end
end

require_relative "sources/ashby"
require_relative "sources/bamboo_hr"
require_relative "sources/greenhouse"
require_relative "sources/lever"
require_relative "sources/page"
require_relative "sources/recruitee"
require_relative "sources/rippling"
require_relative "sources/smart_recruiters"
require_relative "sources/workable"

module Fromhere
  # The hiring systems, by the name used in data/companies.tsv.
  SYSTEMS = [Sources::Ashby, Sources::BambooHR, Sources::Greenhouse, Sources::Lever, Sources::Recruitee, Sources::Rippling,
             Sources::SmartRecruiters, Sources::Workable].to_h { |system| [system.label.downcase, system] }.freeze
end
