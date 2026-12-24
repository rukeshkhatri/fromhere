require_relative "judge"
require_relative "source"

module Fromhere
  # Checks every job of many companies at once.
  class Sweep
    LISTS = 8
    # Forms are read slowly on purpose: Ashby turns away anyone who asks for too many at once.
    FORMS = 4

    # [company, what went wrong] for every hiring page that couldn't be read.
    attr_reader :failures

    # boards is a list such as [[Sources::Lever, "acme", "Acme Inc"]], where the name to show is optional. With words, only
    # jobs that mention one of them count.
    # The block hears how far it is: the step (:lists or :forms), done, total.
    def initialize(boards, country, words: [], cache: nil, http: HTTP.new, &progress)
      @boards = boards
      @country = country
      @words = Sweep.pattern(words)
      @cache = cache
      @http = http
      @progress = progress || proc {}
      @failures = []
    end

    def self.pattern(words)
      words = words.map { |word| Regexp.escape(word).gsub('\ ', '\s+') }
      words.empty? ? // : /(?<![\p{L}\p{N}])(?:#{words.join('|')})(?![\p{L}\p{N}])/i
    end

    def verdicts
      listed = work(:lists, @boards, LISTS) { |system, board, name| list(system.new(board, @http), name) }.flatten(1)
      @failures.sort_by! { |name, _| name.downcase }
      # The form can only close a job, so the closed ones don't need it.
      closed, open = listed.partition { |_, verdict| verdict.answer == :no }
      closed.map(&:last) + work(:forms, open, FORMS) { |source, verdict| look_closer(source, verdict) }
    end

    private

    def list(source, name)
      jobs = @cache ? @cache.fetch("#{source.class.label}-#{source.board}") { source.jobs } : source.jobs
      jobs = jobs.select { |job| wanted?(job) }
      jobs.each { |job| job.company = name } if name
      jobs.map { |job| [source, judge(job)] }
    rescue Error, *SURPRISES => e
      @failures << [name || source.board, e.message]
      []
    end

    def wanted?(job) = job.title.to_s.match?(@words) || job.text.to_s.match?(@words)
    def judge(job) = Judge.new(job, @country).verdict

    def look_closer(source, verdict)
      job = source.complete(verdict.job)
      job.company = verdict.job.company
      judge(job)
    rescue Error, *SURPRISES
      verdict
    end

    # Runs the block for every item in a few threads. Keeps the order.
    def work(step, items, threads)
      queue = Queue.new
      items.each_with_index { |item, index| queue << [item, index] }
      queue.close
      done = Queue.new
      threads.times do
        Thread.new do
          Thread.current.abort_on_exception = true
          while (item, index = queue.pop)
            done << [index, yield(*item)]
          end
        end
      end
      Array.new(items.size) { |count| done.pop.tap { @progress.call(step, count + 1, items.size) } }.sort_by(&:first).map(&:last)
    end
  end
end
