module Fromhere
  module Sources
    class BambooHR < Source
      # What BambooHR's locationType numbers mean.
      WORKPLACES = { "0" => "onsite", "1" => "remote", "2" => "hybrid" }.freeze

      def self.locate(url)
        url[%r{//(?!www\.|api\.)([\w-]+)\.bamboohr\.com(?:/(?:careers|jobs)(?:/(\d+))?|/jobs/view\.php\?id=(\d+))}] && [$1, $2 || $3]
      end

      # The list has no text, only places.
      def jobs
        http.json("#{site}/list").fetch("result").map { |data| build(data["id"], data) }
      end

      def job(id)
        result = http.json("#{site}/#{id}/detail").fetch("result")
        build(id, result.fetch("jobOpening")).tap { |job| job.questions = questions(result["formFields"] || {}) }
      end

      private

      def site = "https://#{board}.bamboohr.com/careers"

      def build(id, data)
        place = data["atsLocation"] || {}
        spot = data["location"] || {}
        locations = [address(place["city"] || spot["city"], place["state"] || spot["state"], place["country"] || spot["addressCountry"])]
        Job.new(id: id.to_s, title: data["jobOpeningName"], company: board, url: "#{site}/#{id}", locations: locations.reject(&:empty?),
                workplace: WORKPLACES[data["locationType"].to_s], text: Text.from_html(data["description"]))
      end

      def questions(fields)
        (fields["customQuestions"] || []).map do |question|
          options = (question["options"] || []).map { |option| (option["text"] || option["label"]).to_s }
          Question.new(label: question["question"].to_s, required: question["isRequired"] == true, options: options)
        end
      end
    end
  end
end
