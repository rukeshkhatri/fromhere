module Fromhere
  module Sources
    # https://github.com/lever/postings-api
    class Lever < Source
      def self.locate(url)
        url[%r{(?:jobs|api)\.(eu\.)?lever\.co/(?:v0/postings/)?([^/?#"]+)(?:/([0-9a-f-]{36}))?}] && ["#{$1}#{$2}", $3]
      end

      def jobs = http.json("#{api}?mode=json").map { |data| build(data) }

      def job(id) = build(http.json("#{api}/#{id}")).tap { |job| job.questions = try_questions(id) }

      def complete(job) = job.tap { job.questions = try_questions(job.id) }

      private

      # The form is only in the apply page, as JSON inside hidden inputs.
      def questions(id)
        page = http.get("https://jobs.#{eu}lever.co/#{company}/#{id}/apply").body
        page.scan(/name="cards\[[^"]*\]\[baseTemplate\]"[^>]*value="([^"]*)"/).flat_map do |(json)|
          JSON.parse(CGI.unescapeHTML(json)).fetch("fields", []).map do |field|
            options = (field["options"] || []).map { |option| option["text"].to_s }
            Question.new(label: field["text"].to_s, required: field["required"] == true, options: options)
          end
        end
      end

      def eu = board.start_with?("eu.") ? "eu." : ""
      def company = board.delete_prefix("eu.")
      def api = "https://api.#{eu}lever.co/v0/postings/#{company}"

      def build(data)
        lists = (data["lists"] || []).map { |list| "#{list['text']}\n#{Text.from_html(list['content'])}" }
        categories = data["categories"] || {}
        workplace = data["workplaceType"]
        Job.new(id: data["id"], title: data["text"], company: company, url: data["hostedUrl"],
                filed: Country[data["country"]]&.name, locations: categories["allLocations"] || [categories["location"]].compact,
                workplace: { "on-site" => "onsite", "unspecified" => nil }.fetch(workplace, workplace),
                text: Text.tidy([data["descriptionPlain"], *lists, data["additionalPlain"]].compact.join("\n")))
      end
    end
  end
end
