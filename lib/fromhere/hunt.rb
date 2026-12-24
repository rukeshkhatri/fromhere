require_relative "source"

module Fromhere
  # Finds the employer's own post of a job on a job board that doesn't link to it. Most companies go by their own name on
  # their hiring system, so this looks there for a company with that name and a job with the same title and text.
  class Hunt
    # Boards add and drop these: "Engineer (m/f/d) - Remote".
    EXTRAS = /\([^)]*\)|\bremote\b/i
    # Workable shuts out anyone who asks for too many companies it doesn't have, so there only known names are used.
    NO_GUESSING = %w[workable].freeze
    # Seconds to wait for all the systems together.
    PATIENCE = 8

    # job is the board's copy.
    def initialize(job, http)
      @job = job
      @http = http
    end

    # The source and the job's id there, or nil.
    def find
      return if @job.employer.empty? || title(@job).empty?

      found = Queue.new
      SYSTEMS.each { |label, system| Thread.new { found << search(label, system) } }
      deadline = now + PATIENCE
      SYSTEMS.size.times do
        hit = found.pop(timeout: [deadline - now, 0].max)
        return hit if hit
      end
      nil
    end

    private

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    def search(label, system)
      boards(label).each do |board|
        source = system.new(board, @http)
        same = source.jobs.select { |job| title(job) == title(@job) }
        next unless same.one?

        job = same.first
        job = source.job(job.id) if job.text.to_s.empty?
        return [source, job.id] if same_text?(job)
      rescue Error, *SURPRISES
        next
      end
      nil
    end

    # The names "Acme Labs" can have on a system: acmelabs, acme-labs, or the one in the list of companies.
    def boards(label)
      known = Data.rows("companies").select { |system, _, company| system == label && Text.fold(company) == @job.employer }.map { |row| row[1] }
      return known if NO_GUESSING.include?(label)

      words = @job.employer.scan(/[a-z0-9]+/)
      [*known, words.join, words.join("-")].uniq
    end

    def title(job) = Text.fold(job.title.to_s.gsub(EXTRAS, " ")).scan(/[\p{L}\p{N}+#]+/).sort

    # Most of the text, because all posts of a company share a few lines about the company.
    def same_text?(job)
      ours, theirs = lines(@job), lines(job)
      (ours & theirs).size * 2 > ours.uniq.size
    end

    def lines(job) = job.sentences.map { |line| Text.fold(line).delete("^a-z0-9") }.select { |line| line.length > 40 }
  end
end
