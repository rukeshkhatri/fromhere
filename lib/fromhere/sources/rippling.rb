module Fromhere
  module Sources
    class Rippling < Source
      def self.locate(url)
        url[%r{ats\.rippling\.com/(?:[a-z]{2}-[A-Z]{2}/)?(?!api/)([\w-]+)(?:/jobs(?:/([0-9a-f-]{36}))?)?}] && [$1, $2]
      end

      # The list has no text, only places.
      def jobs
        http.json(api).group_by { |data| data["uuid"] }.map do |id, copies|
          places = copies.filter_map { |copy| copy.dig("workLocation", "label") }
          Job.new(id: id, title: copies.first["name"], company: board, url: copies.first["url"], locations: places, text: "")
        end
      end

      def job(id)
        data = http.json("#{api}/#{id}")
        Job.new(id: id, title: data["name"], company: board, url: "https://ats.rippling.com/#{board}/jobs/#{id}",
                locations: data["workLocations"], text: Text.from_html((data["description"] || {}).values.join("\n")), questions: questions(data))
      end

      private

      def api = "https://api.rippling.com/platform/api/ats/v1/board/#{board}/jobs"

      def questions(data)
        forms = data.dig("activeJobApplication", "additionalQuestions") || []
        forms.flat_map { |form| form.dig("form", "questions") || [] }.map do |question|
          Question.new(label: question["title"].to_s, required: question["isRequired"] == true, options: question["strChoices"] || [])
        end
      end
    end
  end
end
