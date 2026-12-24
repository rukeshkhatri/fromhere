require_relative "text"

module Fromhere
  # One job post.
  #
  #   locations  the strings in the post's location fields
  #   workplace  "remote", "hybrid", "onsite" or nil
  #   filed      the country the hiring system files the post under, often just the company's own
  #   questions  from the application form, nil when the form couldn't be read
  #   copy       true when this is only what a job board says about the job
  Job = Struct.new(:id, :title, :company, :url, :locations, :workplace, :filed, :text, :questions, :copy, keyword_init: true) do
    def sentences = @sentences ||= Text.sentences(text)
    def english? = Text.english?(text)

    # The company without its "Inc." and capitals.
    def employer = Text.fold(company.to_s.sub(/,?\s+(?:inc|llc|ltd|limited|gmbh|corp|corporation|co|company)\b\.?\z/i, ""))
  end

  Question = Struct.new(:label, :required, :options, keyword_init: true)
end
