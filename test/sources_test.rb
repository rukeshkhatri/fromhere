require_relative "test_helper"

# Every hiring system with made-up jobs in the shape the real ones send.
class SourcesTest < Minitest::Test
  include Fromhere::Sources

  ID = "11111111-2222-3333-4444-555555555555".freeze
  PERMIT = "Are you authorized to work in the US?".freeze

  def assert_question(label, options, job)
    asked = job.questions.fetch(0)

    assert_equal [label, true, options], [asked.label, asked.required, asked.options]
  end

  def test_ashby
    posting = { "id" => ID, "title" => "Engineer", "location" => "Remote", "secondaryLocations" => [{ "location" => "Berlin" }], "workplaceType" => "Remote",
                "jobUrl" => "https://jobs.ashbyhq.com/acme/#{ID}", "descriptionPlain" => "Join us." }
    field = { "title" => PERMIT, "selectableValues" => [{ "label" => "Yes" }, { "label" => "No" }] }
    form = { "sections" => [{ "fieldEntries" => [{ "isRequired" => true, "field" => field }, { "isRequired" => false }] }] }
    http = FakeHTTP.new("https://api.ashbyhq.com/posting-api/job-board/acme" => { "jobs" => [posting] },
                        Ashby::FORM => { "data" => { "jobPosting" => { "applicationForm" => form } } })

    job = Ashby.new("acme", http).job(ID)

    assert_equal ["Engineer", %w[Remote Berlin], "remote", "Join us."], [job.title, job.locations, job.workplace, job.text]
    assert_question PERMIT, %w[Yes No], job
    assert_raises(Fromhere::NotFound) { Ashby.new("acme", http).job("gone") }
  end

  def test_ashby_job_whose_form_cannot_be_read
    http = FakeHTTP.new("https://api.ashbyhq.com/posting-api/job-board/acme" => { "jobs" => [{ "id" => ID, "title" => "Engineer" }] },
                        Ashby::FORM => Fromhere::TooManyRequests.new("slow down"))

    assert_nil Ashby.new("acme", http).job(ID).questions
  end

  def test_greenhouse
    data = { "id" => 7, "title" => "Engineer", "company_name" => "Acme", "absolute_url" => "https://acme.test/7", "location" => { "name" => "Remote, US" },
             "content" => "&lt;p&gt;Join us.&lt;/p&gt;",
             "questions" => [{ "label" => PERMIT, "required" => true, "fields" => [{ "values" => [{ "label" => "Yes" }, { "label" => "No" }] }] }] }
    http = FakeHTTP.new("https://boards-api.greenhouse.io/v1/boards/acme/jobs/7?questions=true" => data,
                        "https://boards-api.greenhouse.io/v1/boards/acme/jobs?content=true" => { "jobs" => [data] })

    job = Greenhouse.new("acme", http).job("7")

    assert_equal ["Acme", ["Remote, US"], "Join us."], [job.company, job.locations, job.text]
    assert_question PERMIT, %w[Yes No], job
    assert_equal %w[7], Greenhouse.new("acme", http).jobs.map(&:id)
  end

  def test_lever
    data = { "id" => ID, "text" => "Engineer", "country" => "US", "workplaceType" => "on-site", "categories" => { "allLocations" => ["London"] },
             "descriptionPlain" => "Join us.", "lists" => [{ "text" => "You", "content" => "<li>Know Ruby</li>" }] }
    card = JSON.generate("fields" => [{ "text" => PERMIT, "required" => true, "options" => [{ "text" => "Yes" }, { "text" => "No" }] }])
    http = FakeHTTP.new("https://api.eu.lever.co/v0/postings/acme/#{ID}" => data,
                        "https://jobs.eu.lever.co/acme/#{ID}/apply" => %(<input name="cards[1][baseTemplate]" type="hidden" value="#{CGI.escapeHTML(card)}">))

    job = Lever.new("eu.acme", http).job(ID)

    assert_equal ["United States", "onsite", "Join us.\nYou\nKnow Ruby"], [job.filed, job.workplace, job.text]
    assert_question PERMIT, %w[Yes No], job
  end

  def test_recruitee
    data = { "slug" => "engineer", "title" => "Engineer", "company_name" => "Acme", "remote" => true, "locations" => [{ "city" => "Leuven", "country" => "Belgium" }],
             "description" => "<p>Join us.</p>", "requirements" => "<p>Ruby</p>",
             "open_questions" => [{ "body" => PERMIT, "required" => true, "open_question_options" => [{ "body" => "Yes" }, { "body" => "No" }] }] }
    http = FakeHTTP.new("https://acme.recruitee.com/api/offers/engineer" => { "offer" => data })

    job = Recruitee.new("acme", http).job("engineer")

    assert_equal [["Leuven, Belgium"], "remote", "Join us.\nRuby"], [job.locations, job.workplace, job.text]
    assert_question PERMIT, %w[Yes No], job
  end

  def test_rippling
    api = "https://api.rippling.com/platform/api/ats/v1/board/acme/jobs"
    form = { "form" => { "questions" => [{ "title" => PERMIT, "isRequired" => true, "strChoices" => %w[Yes No] }] } }
    http = FakeHTTP.new(api => [{ "uuid" => ID, "name" => "Engineer", "workLocation" => { "label" => "Remote (US)" } },
                                { "uuid" => ID, "name" => "Engineer", "workLocation" => { "label" => "Remote (Canada)" } }],
                        "#{api}/#{ID}" => { "name" => "Engineer", "workLocations" => ["Remote (US)"], "description" => { "role" => "<p>Join us.</p>" },
                                            "activeJobApplication" => { "additionalQuestions" => [form] } })

    assert_equal [["Remote (US)", "Remote (Canada)"]], Rippling.new("acme", http).jobs.map(&:locations)
    assert_question PERMIT, %w[Yes No], Rippling.new("acme", http).job(ID)
  end

  def test_bamboohr
    opening = { "jobOpeningName" => "Engineer", "locationType" => "1", "atsLocation" => { "city" => "Oslo", "country" => "Norway" }, "description" => "<p>Join us.</p>" }
    fields = { "customQuestions" => [{ "question" => PERMIT, "isRequired" => true, "options" => [{ "text" => "Yes" }, { "text" => "No" }] }] }
    http = FakeHTTP.new("https://acme.bamboohr.com/careers/7/detail" => { "result" => { "jobOpening" => opening, "formFields" => fields } })

    job = BambooHR.new("acme", http).job("7")

    assert_equal [["Oslo, Norway"], "remote"], [job.locations, job.workplace]
    assert_question PERMIT, %w[Yes No], job
  end

  def test_smartrecruiters_reads_every_page_of_the_list
    api = "https://api.smartrecruiters.com/v1/companies/Acme/postings"
    page = ->(ids) { { "totalFound" => 101, "content" => ids.map { |id| { "id" => id.to_s, "name" => "Engineer", "location" => { "city" => "Porto", "country" => "pt" } } } } }
    http = FakeHTTP.new("#{api}?limit=100&offset=0" => page.call(1..100), "#{api}?limit=100&offset=100" => page.call([101]))

    jobs = SmartRecruiters.new("Acme", http).jobs

    assert_equal 101, jobs.size
    assert_equal ["Porto, Portugal"], jobs.first.locations
  end

  def test_workable
    listed = { "shortcode" => "ABC", "title" => "Engineer", "telecommuting" => true, "description" => "Join us." }
    places = [{ "city" => "Athens", "country" => "Greece" }, { "city" => "Paris", "country" => "France" }]
    http = FakeHTTP.new(
      "https://apply.workable.com/api/v1/widget/accounts/acme?details=true" => { "name" => "Acme", "jobs" => places.map { |place| listed.merge("locations" => [place]) } },
      "https://apply.workable.com/api/v2/accounts/acme/jobs/ABC" => { "title" => "Engineer", "workplace" => "on_site", "description" => "<p>Join us.</p>",
                                                                      "locations" => [{ "country" => "Greece", "hidden" => true }] },
      "https://apply.workable.com/api/v1/jobs/ABC/form" => [{ "fields" => [{ "label" => PERMIT, "required" => true, "options" => [{ "body" => "Yes" }, { "body" => "No" }] }] }]
    )

    assert_equal [["Athens, Greece", "Paris, France"]], Workable.new("acme", http).jobs.map(&:locations)
    job = Workable.new("acme", http).job("ABC")

    assert_equal [[], "Greece", "onsite"], [job.locations, job.filed, job.workplace]
    assert_question PERMIT, %w[Yes No], job
  end
end
