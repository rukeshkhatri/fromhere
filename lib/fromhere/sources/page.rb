module Fromhere
  module Sources
    # Any other web page with one job on it. Most have schema.org data for search engines:
    # https://developers.google.com/search/docs/appearance/structured-data/job-posting
    class Page < Source
      SCRIPT = %r{<script[^>]*\bapplication/ld\+json\b[^>]*>(.*?)</script>}mi
      AROUND = %r{<(script|style|noscript|svg|nav|header|footer|form|template)\b.*?</\1>}mi

      # "Remote Engineer at Acme - Some Job Board"
      AT_COMPANY = /\A(?:remote\s)?(?<title>.+)\s(?:at\s|@\s?)(?<company>\S.*?)(?:\s[-–|·]\s.*)?\z/i

      # Hiring systems that aren't read in their own way (yet), but where the page is the employer's own.
      HIRING_SYSTEM = /(?:\A|\.)(?:myworkdayjobs|myworkdaysite|icims|jobvite|taleo|successfactors|oraclecloud|teamtailor|personio|breezy|pinpointhq|
                       applytojob|comeet|jobscore|homerun|zohorecruit|paylocity|ultipro|dayforcehcm|gem|dover)\.\w+\z/x

      MIN_WORDS = 60

      def self.label = "the page"

      # board is a page that has already been read.
      def job(_id = nil)
        found = described || plain
        raise Error, "there's no job text on that page (some pages only fill in inside a browser)" if found.text.scan(/\p{L}{2,}/).size < MIN_WORDS

        found.tap { found.copy = !found.employer.empty? && !own_site?(found.employer) }
      end

      # Says whether the page describes its job in a way programs can read.
      def described
        data = board.body.scan(SCRIPT).filter_map { |(json)| posting(parse(json)) }.first
        data && build(data)
      end

      private

      def own_site?(employer)
        host = URI(board.url).host
        host.match?(HIRING_SYSTEM) || host.delete("^a-z0-9").include?(employer.delete("^a-z0-9"))
      end

      def parse(json)
        JSON.parse(json.strip)
      rescue JSON::ParserError
        nil
      end

      def posting(data)
        case data
        when Array then data.filter_map { |item| posting(item) }.first
        when Hash then Array(data["@type"]).include?("JobPosting") ? data : posting(data["@graph"])
        end
      end

      def build(data)
        countries, filed = allowed(data)
        offices = list(data["jobLocation"]).map { |place| street(place["address"]) }
        known = countries.any? || filed
        remote = known || Array(data["jobLocationType"]).include?("TELECOMMUTE")
        employer = data["hiringOrganization"]
        Job.new(title: Text.from_html(CGI.unescapeHTML(data["title"].to_s)), company: employer.is_a?(Hash) ? employer["name"] : employer,
                url: board.url, locations: (known ? countries : offices).reject(&:empty?), workplace: ("remote" if remote),
                filed: filed, text: Text.from_html(data["description"]))
      end

      # Search engines insist on a country, so some sites fill in one that the page itself never mentions.
      def allowed(data)
        names = list(data["applicantLocationRequirements"]).flat_map { |place| Array(place["name"]) }.map { |name| country(name) }
        names.empty? || names.any? { |name| visible.include?(name) } ? [names, nil] : [[], names.join(", ")]
      end

      def list(value) = [value].flatten.grep(Hash)

      def street(spot)
        return spot.to_s unless spot.is_a?(Hash)

        address(spot["addressLocality"], spot["addressRegion"], country(spot["addressCountry"]))
      end

      # "NP", "Nepal" or {"name": "Nepal"}
      def country(value)
        value = value["name"] if value.is_a?(Hash)
        Country[value.to_s]&.name || value.to_s
      end

      def plain
        title = Text.from_html(board.body[%r{<title[^>]*>(.*?)</title>}mi, 1]).tr("\n", " ")
        parts = AT_COMPANY.match(title)
        Job.new(title: parts ? parts[:title] : title, company: parts && parts[:company], url: board.url, text: visible)
      end

      def visible = @visible ||= Text.from_html(board.body.sub(/\A.*?<body/mi, "<body").gsub(AROUND, "\n"))
    end
  end
end
