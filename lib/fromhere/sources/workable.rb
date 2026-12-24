module Fromhere
  module Sources
    class Workable < Source
      API = "https://apply.workable.com/api".freeze

      def self.locate(url)
        case url
        when %r{apply\.workable\.com/(?:api/v\d/(?:widget/)?accounts/)?(?!api/|j/)([\w-]+)(?:/j(?:obs)?/(\w+))?} then [$1, $2]
        when %r{//(?!www\.|apply\.)([\w-]+)\.workable\.com/(?:jobs|j)/(\w+)} then [$1, $2]
        end
      end

      # A job in five cities is listed five times.
      def jobs
        data = http.json("#{API}/v1/widget/accounts/#{board}?details=true")
        data.fetch("jobs").group_by { |job| job["shortcode"] }.map do |id, copies|
          job = copies.first
          listed = copies.flat_map { |copy| copy["locations"] || [copy] }
          Job.new(id: id, title: job["title"], company: data["name"], url: job["url"], locations: places(listed), filed: filed(listed),
                  workplace: job["telecommuting"] ? "remote" : nil, text: Text.from_html(job["description"]))
        end
      end

      def job(id)
        data = http.json("#{API}/v2/accounts/#{board}/jobs/#{id}")
        html = data.values_at("description", "requirements", "benefits").join("\n")
        listed = data["locations"] || [data["location"]].compact
        Job.new(id: id, title: data["title"], company: board, url: "https://apply.workable.com/#{board}/j/#{id}",
                locations: places(listed), filed: filed(listed),
                workplace: data["workplace"].to_s.delete("_"), text: Text.from_html(html), questions: try_questions(id))
      end

      def complete(job) = job.tap { job.questions = try_questions(job.id) }

      private

      def questions(id)
        http.json("#{API}/v1/jobs/#{id}/form").flat_map { |section| section["fields"] || [] }.map do |field|
          options = (field["options"] || []).map { |option| (option["body"] || option["label"] || option["value"]).to_s }
          Question.new(label: field["label"].to_s, required: field["required"] == true, options: options)
        end
      end

      def places(list) = list.reject { |place| place["hidden"] }.map { |place| address(place["city"], place["country"]) }.uniq

      # Employers can hide the location from applicants.
      def filed(list) = list.select { |place| place["hidden"] }.map { |place| place["country"].to_s }.uniq.first
    end
  end
end
