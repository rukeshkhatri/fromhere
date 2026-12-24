module Fromhere
  module Sources
    # https://developers.greenhouse.io/job-board.html
    class Greenhouse < Source
      API = "https://boards-api.greenhouse.io/v1/boards".freeze

      def self.locate(url)
        case url
        when %r{greenhouse\.io/embed/job_app\?(?=.*\bfor=([\w-]+))(?=.*\b(?:token|gh_jid)=(\d+))} then [$1, $2]
        when %r{greenhouse\.io/embed/job_(?:board|app)(?:/js)?\?(?:.*&)?for=([\w-]+)} then [$1, url[/[?&]gh_jid=(\d+)/, 1]]
        when %r{(?:boards|job-boards)(?:\.eu)?\.greenhouse\.io/(?!embed/)([\w-]+)(?:/jobs/(\d+))?} then [$1, $2]
        when %r{boards-api\.greenhouse\.io/v1/boards/([\w-]+)(?:/jobs/(\d+))?} then [$1, $2]
        end
      end

      def jobs = http.json("#{API}/#{board}/jobs?content=true").fetch("jobs").map { |data| build(data) }

      def job(id)
        data = http.json("#{API}/#{board}/jobs/#{id}?questions=true")
        build(data).tap { |job| job.questions = questions(data) }
      end

      private

      def build(data)
        Job.new(id: data["id"].to_s, title: data["title"], company: data["company_name"] || board, url: data["absolute_url"],
                locations: [data.dig("location", "name")].compact, text: Text.from_html(data["content"]))
      end

      def questions(data)
        (data.fetch("questions", []) + (data["location_questions"] || [])).map do |question|
          options = (question["fields"] || []).flat_map { |field| field["values"] || [] }.map { |value| value["label"].to_s }
          Question.new(label: question["label"].to_s, required: question["required"] == true, options: options)
        end
      end
    end
  end
end
