module Fromhere
  module Sources
    # https://developers.ashbyhq.com/docs/public-job-posting-api
    class Ashby < Source
      API = "https://api.ashbyhq.com/posting-api/job-board".freeze
      FORM = "https://jobs.ashbyhq.com/api/non-user-graphql?op=ApiJobPosting".freeze
      FORM_QUERY = <<~GRAPHQL.freeze
        query ApiJobPosting($organizationHostedJobsPageName: String!, $jobPostingId: String!) {
          jobPosting(organizationHostedJobsPageName: $organizationHostedJobsPageName, jobPostingId: $jobPostingId) {
            applicationForm { sections { fieldEntries { ... on FormFieldEntry { isRequired field } } } }
          }
        }
      GRAPHQL

      def self.locate(url)
        url[%r{(?:jobs\.ashbyhq\.com|api\.ashbyhq\.com/posting-api/job-board)/([^/?#"]+)(?:/([0-9a-f-]{36}))?}] && [$1, $2]
      end

      def jobs = http.json("#{API}/#{board}").fetch("jobs").map { |data| build(data) }

      def job(id)
        data = http.json("#{API}/#{board}").fetch("jobs").find { |posting| posting["id"] == id }
        raise NotFound, "it isn't there any more" unless data

        build(data).tap { |job| job.questions = try_questions(id) }
      end

      def complete(job) = job.tap { job.questions = try_questions(job.id) }

      private

      # Ashby has no documented way to read the form, so this asks the same endpoint as its own job page.
      def questions(id)
        answer = http.post_json(FORM, operationName: "ApiJobPosting", query: FORM_QUERY,
                                      variables: { organizationHostedJobsPageName: company, jobPostingId: id })
        sections = answer.dig("data", "jobPosting", "applicationForm", "sections") || []
        sections.flat_map { |section| section["fieldEntries"] }.filter_map do |entry|
          field = entry["field"] or next
          options = (field["selectableValues"] || []).map { |value| value["label"].to_s }
          Question.new(label: field["title"].to_s, required: entry["isRequired"] == true, options: options)
        end
      end

      def build(data)
        locations = [data["location"], *(data["secondaryLocations"] || []).map { |place| place["location"] }]
        Job.new(id: data["id"], title: data["title"], company: company, url: data["jobUrl"], locations: locations.compact,
                workplace: data["workplaceType"]&.downcase, text: Text.tidy(data["descriptionPlain"] || Text.from_html(data["descriptionHtml"])))
      end

      def company = URI.decode_www_form_component(board)
    end
  end
end
