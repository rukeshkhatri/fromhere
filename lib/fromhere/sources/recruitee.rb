module Fromhere
  module Sources
    # https://docs.recruitee.com/reference/offers
    class Recruitee < Source
      def self.locate(url)
        url[%r{//(?!www\.|docs\.|api\.|app\.)([\w-]+)\.recruitee\.com(?:/(?:api/offers|o)/([\w-]+))?}] && [$1, $2]
      end

      def jobs = http.json("#{api}/").fetch("offers").map { |data| build(data) }
      def job(id) = build(http.json("#{api}/#{id}").fetch("offer"))

      def complete(job) = job

      private

      def api = "https://#{board}.recruitee.com/api/offers"

      def build(data)
        places = (data["locations"] || []).map { |place| address(place["name"], place["city"], place["country"]) }
        workplace = %w[remote hybrid on_site].find { |kind| data[kind] }
        Job.new(id: data["slug"], title: data["title"], company: data["company_name"], url: data["careers_url"],
                locations: places.empty? ? [data["location"]].compact : places, workplace: workplace&.delete("_"),
                text: Text.from_html("#{data['description']}\n#{data['requirements']}"), questions: questions(data))
      end

      def questions(data)
        (data["open_questions"] || []).map do |question|
          options = (question["open_question_options"] || []).map { |option| option["body"].to_s }
          Question.new(label: question["body"].to_s, required: question["required"] == true, options: options)
        end
      end
    end
  end
end
