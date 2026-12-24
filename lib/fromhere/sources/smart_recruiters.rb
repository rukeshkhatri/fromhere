module Fromhere
  module Sources
    # https://developers.smartrecruiters.com/docs/posting-api
    class SmartRecruiters < Source
      PAGE = 100

      def self.locate(url)
        url[%r{(?:jobs|careers|api)\.smartrecruiters\.com/(?:v1/companies/)?(?!sr-|oneclick-ui)([\w-]+)(?:/(?:postings/)?(\d{6,}))?}] && [$1, $2]
      end

      # The list has no text, only places.
      def jobs
        found = []
        loop do
          page = http.json("#{api}?limit=#{PAGE}&offset=#{found.size}")
          found += page.fetch("content")
          return found.map { |data| build(data) } if page["content"].empty? || found.size >= page["totalFound"].to_i
        end
      end

      def job(id) = build(http.json("#{api}/#{id}"))

      private

      def api = "https://api.smartrecruiters.com/v1/companies/#{board}/postings"

      def build(data)
        place = data["location"] || {}
        country = Country[place["country"].to_s.upcase]&.name || place["country"]
        sections = (data.dig("jobAd", "sections") || {}).values.map { |section| Text.from_html(section["text"]) }
        Job.new(id: data["id"], title: data["name"], company: data.dig("company", "name"),
                url: data["postingUrl"] || "https://jobs.smartrecruiters.com/#{board}/#{data['id']}",
                locations: [address(place["city"], country)], text: sections.join("\n"),
                workplace: %w[remote hybrid].find { |kind| place[kind] })
      end
    end
  end
end
