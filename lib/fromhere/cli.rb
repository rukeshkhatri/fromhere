require "did_you_mean"
require "optparse"
require_relative "../fromhere"
require_relative "cache"
require_relative "report"

module Fromhere
  # The command line.
  class CLI
    HELP = <<~TEXT.freeze
      Is this remote job really open to people where you live?

        fromhere LINK...       check a job, several jobs, or a company's whole hiring page
        fromhere scan WORDS    search the hiring pages of %<companies>d companies, for example
                               fromhere scan ruby on rails, elixir

      Options:
    TEXT
    FOOT = <<~TEXT.freeze

      Exit status: 0 if a job is open to you, 1 if none is, 2 if that's unclear, 3 if something went wrong.
    TEXT
    # Links read at the same time.
    AT_ONCE = 4

    def initialize(out: $stdout, err: $stderr, env: ENV, http: HTTP.new, companies: Data.rows("companies"))
      @out = out
      @err = err
      @env = env
      @http = http
      @companies = companies
      @options = {}
    end

    # Returns the exit status.
    def run(args)
      args = parser.parse(args, into: @options)
      return say("fromhere #{VERSION}") if @options[:version]
      return say(parser.help) if @options[:help]
      raise Error, "give me a link to a job, or something to scan for (see fromhere --help)" if args.empty?

      args.first == "scan" ? scan(args.drop(1).join(" ")) : links(args)
    rescue Error, OptionParser::ParseError => e
      @err.puts "fromhere: #{e.message}"
      3
    rescue Interrupt, Errno::EPIPE
      130
    end

    private

    def parser
      @parser ||= OptionParser.new(format(HELP, companies: @companies.size), 24) do |parser|
        parser.on("-f", "--from COUNTRY", "where you live (or set FROMHERE_COUNTRY; else it's guessed from your clock)")
        parser.on("-a", "--all", "also list the jobs that are closed to you")
        parser.on("-j", "--json", "print JSON, for scripts")
        parser.on("--fresh", "don't reuse job lists saved by a scan in the last #{Cache::HOURS} hours")
        parser.on("-v", "--version")
        parser.on("-h", "--help")
        parser.separator(FOOT)
      end
    end

    def say(text)
      @out.puts text
      0
    end

    def country = @country ||= pick_country

    def pick_country
      name = @options[:from] || @env["FROMHERE_COUNTRY"].to_s
      return Country.find(name) || raise(Error, unknown(name)) unless name.empty?

      here = Country.here or raise Error, "I can't tell where you live. Add --from, for example --from Nepal"
      @err.puts "Checking for #{here}, going by your clock. Use --from for another country.", "" unless @options[:json]
      here
    end

    def unknown(name)
      guess = DidYouMean::SpellChecker.new(dictionary: Country.all.values.map(&:name)).correct(name).first
      "I don't know a country called #{name}#{" (did you mean #{guess}?)" if guess}"
    end

    def links(links)
      words = links.grep_v(/[.:]/)
      raise Error, "#{words.first} isn't a link. To search for jobs, use: fromhere scan #{links.join(' ')}" if words.any?

      country
      links = links.map { |link| link.include?("://") ? link : "https://#{link}" }
      checked = links.each_slice(AT_ONCE).flat_map { |some| some.map { |link| Thread.new { check(link) } }.map(&:value) }
      shown, closed = checked.transpose.map(&:flatten)
      show(shown, closed)
      @failed && shown.none? { |verdict| verdict.answer == :yes } ? 3 : status(shown)
    end

    # Returns the verdicts to show and the ones to count.
    def check(link)
      found = Link.new(link, @http).find
      return [[Judge.new(found.source.job(found.id), country).verdict], []] if found.id

      sweep = sweep_over([[found.source.class, found.source.board]])
      verdicts = sweep.verdicts
      raise Error, sweep.failures.first.last if sweep.failures.any?
      raise Error, "no open jobs there" if verdicts.empty?

      split(verdicts)
    rescue Error, *SURPRISES => e
      @failed = true
      @err.puts "#{clear}#{link}: #{e.is_a?(Error) ? e.message : "I don't understand that page (#{e.message})"}"
      [[], []]
    end

    def scan(words)
      words = words.split(",").map(&:strip).reject(&:empty?)
      raise Error, "tell me what to scan for, for example: fromhere scan ruby on rails" if words.empty?

      boards = @companies.map { |system, *rest| [SYSTEMS.fetch(system), *rest] }
      sweep = sweep_over(boards, words: words, cache: Cache.new(Cache.folder(@env), fresh: @options[:fresh]))
      titles = Sweep.pattern(words)
      verdicts = sweep.verdicts.partition { |verdict| verdict.job.title.to_s.match?(titles) }.flatten(1)
      @err.print clear
      report_failures(sweep.failures)
      @err.puts "No open job mentions #{words.join(' or ')}." if verdicts.empty?
      show(*split(verdicts))
      status(verdicts)
    end

    def report_failures(failures)
      return if failures.empty?
      raise Error, "no hiring page could be read (#{failures.first.last})" if failures.size == @companies.size

      failures.group_by(&:last).each do |message, failed|
        names = failed.map(&:first)
        names = [*names.first(5), "#{names.size - 5} more"] if names.size > 6
        @err.puts "Couldn't read #{names.join(', ')}: #{message}"
      end
      @err.puts
    end

    def sweep_over(boards, **options)
      Sweep.new(boards, country, http: @http, **options) do |step, done, total|
        @err.print "#{clear}Reading #{step == :lists ? 'hiring pages' : 'application forms'}: #{done} of #{total}" if @err.tty?
      end
    end

    # Wipes the line that shows the progress.
    def clear = @err.tty? ? "\r\e[K" : ""

    def split(verdicts)
      @options[:all] ? [verdicts, []] : verdicts.partition { |verdict| verdict.answer != :no }
    end

    def show(verdicts, closed)
      verdicts = %i[yes maybe no].flat_map { |answer| verdicts.select { |verdict| verdict.answer == answer } }
      return @out.puts Report.json(verdicts) if @options[:json]

      report = Report.new(@out, color: @out.tty? && !@env.key?("NO_COLOR"))
      verdicts.each { |verdict| report.print(verdict) }
      report.count(closed, more: verdicts.any?) if closed.any?
    end

    def status(verdicts)
      answers = verdicts.map(&:answer)
      return 0 if answers.include?(:yes)

      answers.include?(:maybe) ? 2 : 1
    end
  end
end
