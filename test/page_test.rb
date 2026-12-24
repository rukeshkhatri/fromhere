require_relative "test_helper"

class PageTest < Minitest::Test
  TEXT = "You will work with our team on tools that people use every day. #{'We care about good work and clear words. ' * 10}".freeze

  def read(html, url = "https://acme.test/jobs/1") = Fromhere::Sources::Page.new(Fromhere::HTTP::Page.new(url, html)).job

  def posting(**fields)
    data = { "@type" => "JobPosting", "title" => "Engineer &amp;#038; Writer", "description" => "<p>#{TEXT}</p>", "hiringOrganization" => { "name" => "Acme" } }
    %(<html><head><script type="application/ld+json">#{JSON.generate('@graph' => [data.merge(fields.transform_keys(&:to_s))])}</script></head>)
  end

  def test_a_page_that_describes_its_job
    html = posting(jobLocationType: "TELECOMMUTE", applicantLocationRequirements: [{ "@type" => "Country", "name" => "NP" }])
    job = read("#{html}<body>Open to people in Nepal</body>")

    assert_equal ["Engineer & Writer", "Acme", ["Nepal"], "remote", nil], [job.title, job.company, job.locations, job.workplace, job.filed]
  end

  def test_a_country_only_search_engines_see
    html = posting(jobLocationType: "TELECOMMUTE", applicantLocationRequirements: { "name" => "USA" })
    job = read("#{html}<body>#{TEXT}</body>")

    assert_equal [[], "USA"], [job.locations, job.filed]
  end

  def test_an_office
    job = read(posting(jobLocation: { "address" => { "addressLocality" => "Berlin", "addressCountry" => "DE" } }))

    assert_equal [["Berlin, Germany"], nil], [job.locations, job.workplace]
  end

  def test_a_plain_page
    job = read("<html><head><title>Engineer</title></head><body><nav>US site</nav><p>#{TEXT}</p><p>EU only</p></body></html>")

    assert_equal "Engineer", job.title
    refute_includes job.text, "US site"
    assert_equal :no, verdict(job, "NP").answer
  end

  def test_a_copy_on_a_job_board
    html = "<title>Remote Head of Sales at Scale at Acme, Inc. - Some Board</title><body>#{TEXT}</body>"
    job = read(html, "https://board.test/1")

    assert_equal ["Head of Sales at Scale", "Acme, Inc.", "acme", true], [job.title, job.company, job.employer, job.copy]
    refute read(html, "https://www.acme.test/jobs/1").copy
    refute read(html, "https://wd5.myworkdayjobs.com/en-US/jobs/1").copy
  end

  def test_a_page_without_a_job
    error = assert_raises(Fromhere::Error) { read("<html><body>{{company.name}} Loading...</body></html>") }

    assert_match "no job text", error.message
  end
end
