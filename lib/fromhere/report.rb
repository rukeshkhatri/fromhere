require "json"

module Fromhere
  # Puts verdicts into plain words.
  class Report
    MARKS = { yes: "✓ Yes", maybe: "? Maybe", no: "✗ No" }.freeze
    COLORS = { yes: 32, maybe: 33, no: 31 }.freeze
    GREY = 90

    def initialize(out, color: false)
      @out = out
      @color = color
    end

    def print(verdict)
      job = verdict.job
      heading = [paint(MARKS[verdict.answer], COLORS[verdict.answer]), job.title, job.company]
      @out.puts heading.reject { |part| part.to_s.empty? }.join(" · ")
      lines(verdict).each { |line| @out.puts "  #{line}" }
      @out.puts "  #{paint(job.url, GREY)}", ""
    end

    # closed are the jobs that were left out, more says whether there were others.
    def count(closed, more:)
      noun, verb = closed.one? ? ["job", "isn't"] : ["jobs", "aren't"]
      jobs = more ? "#{closed.size} more" : "The #{closed.size} #{noun} found"
      @out.puts "#{jobs} #{verb} open to people in #{closed.first.country}. Add --all to see why."
    end

    def lines(verdict)
      lines = (verdict.reasons + verdict.hints).map { |reason| explain(reason, verdict.country) }
      lines.unshift("Nothing says where you have to live.") if verdict.reasons.empty?
      return lines if verdict.answer == :no

      lines << "The post isn't in English, so only its location and its form could be read." unless verdict.job.english?
      if verdict.job.copy
        lines << "This is a job board's copy. The employer's own post and form may say more."
      elsif verdict.job.questions.nil?
        lines << "The application form couldn't be read, so look at its questions too."
      end
      lines
    end

    def explain(reason, country)
      quote = "“#{reason.quote}”"
      case reason.about
      when :office then "It's done at an office: #{quote}"
      when :not_remote then "Nothing says it can be done from home. Location: #{quote}"
      when :filed then "Filed under #{quote}, which is often just the company's own country."
      when :part then "Only some places in #{country}: #{quote}"
      when :listed then "The form has #{country} on its list: #{quote}"
      when :hours then "Working hours: #{quote}"
      when :wish then "A wish, not a must: #{quote}"
      else "#{{ location: 'Location', title: 'Title', post: 'The post says', form: 'The form asks' }[reason.from]}: #{quote}"
      end
    end

    # For scripts.
    def self.json(verdicts)
      JSON.pretty_generate(verdicts.map do |verdict|
        job = verdict.job
        { answer: verdict.answer, country: verdict.country.code, title: job.title, company: job.company, url: job.url,
          locations: job.locations || [], form_read: !job.questions.nil?, job_board_copy: job.copy == true,
          reasons: verdict.reasons.map(&:to_h), hints: verdict.hints.map(&:to_h) }
      end)
    end

    private

    def paint(text, color) = @color ? "\e[#{color}m#{text}\e[0m" : text
  end
end
