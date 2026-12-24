require_relative "test_helper"

class LinkTest < Minitest::Test
  ID = "11111111-2222-3333-4444-555555555555".freeze

  def find(url, replies = {})
    found = Fromhere::Link.new(url, FakeHTTP.new(replies)).find
    [found.source.class.label, found.source.board, found.id]
  end

  def test_links_to_the_hiring_systems
    {
      "https://jobs.ashbyhq.com/acme/#{ID}/application?utm_source=x" => ["Ashby", "acme", ID],
      "https://jobs.ashbyhq.com/acme" => ["Ashby", "acme", nil],
      "https://job-boards.greenhouse.io/acme/jobs/123" => %w[Greenhouse acme 123],
      "https://boards.eu.greenhouse.io/acme/jobs/123" => %w[Greenhouse acme 123],
      "https://boards.greenhouse.io/embed/job_app?token=123&for=acme" => %w[Greenhouse acme 123],
      "https://jobs.lever.co/acme/#{ID}/apply" => ["Lever", "acme", ID],
      "https://jobs.eu.lever.co/acme" => ["Lever", "eu.acme", nil],
      "https://acme.recruitee.com/o/engineer" => %w[Recruitee acme engineer],
      "https://ats.rippling.com/en-GB/acme/jobs/#{ID}" => ["Rippling", "acme", ID],
      "https://acme.bamboohr.com/careers/42" => %w[BambooHR acme 42],
      "https://jobs.smartrecruiters.com/Acme/744000012345678-engineer" => %w[SmartRecruiters Acme 744000012345678],
      "https://apply.workable.com/acme/j/ABC123/" => %w[Workable acme ABC123]
    }.each { |url, found| assert_equal found, find(url), url }
  end

  def test_a_redirect_to_a_hiring_system
    replies = { "https://board.test/go/9" => ["https://jobs.lever.co/acme/#{ID}", ""] }

    assert_equal ["Lever", "acme", ID], find("https://board.test/go/9", replies)
  end

  def test_a_company_site_with_the_job_id_in_its_address
    page = '<script src="https://boards.greenhouse.io/embed/job_board/js?for=acmeinc"></script>'

    assert_equal %w[Greenhouse acmeinc 123], find("https://www.acme.test/careers?gh_jid=123", "https://www.acme.test/careers?gh_jid=123" => page)
    assert_equal %w[Greenhouse acme 123], find("https://www.acme.test/careers?gh_jid=123", "https://www.acme.test/careers?gh_jid=123" => "")
  end

  def test_a_job_board_page_that_links_to_the_post
    page = %(<a href="https://jobs.lever.co/other/#{ID}">Similar</a> <a class="b" href="https://jobs.ashbyhq.com/acme/#{ID}?ref=x"><b>Apply</b> now</a>)

    assert_equal ["Ashby", "acme", ID], find("https://board.test/1", "https://board.test/1" => page)
  end

  def test_a_careers_page
    page = '{"url":"https:\/\/jobs.lever.co\/acme"}'

    assert_equal ["Lever", "acme", nil], find("https://acme.test/careers", "https://acme.test/careers" => page)
  end

  def test_any_other_page
    assert_equal ["the page", "https://acme.test/job"], find_page("https://acme.test/job", "https://acme.test/job" => long_text)
  end

  def test_an_apply_link_to_another_site
    posting = '<script type="application/ld+json">{"@type":"JobPosting","title":"Engineer"}</script>'
    replies = {
      "https://board.test/1" => %(<a href="/sign-up">Sign up to apply</a> <a href="/go/1">Apply</a> <a href="#form">Apply here</a> #{long_text}),
      "https://board.test/go/1" => ["https://acme.test/jobs/1", posting]
    }

    assert_equal ["the page", "https://acme.test/jobs/1"], find_page("https://board.test/1", replies)

    replies["https://board.test/go/1"] = ["https://jobs.lever.co/acme/#{ID}", ""]

    assert_equal ["Lever", "acme", ID], find("https://board.test/1", replies)

    replies["https://board.test/go/1"] = ["https://board.test/premium", posting]

    assert_equal ["the page", "https://board.test/1"], find_page("https://board.test/1", replies)
  end

  def test_a_job_board_that_hides_the_post
    page = "<title>Remote Engineer at Acme - Some Board</title><body>#{long_text}</body>"
    replies = { "https://board.test/1" => page, "https://api.ashbyhq.com/posting-api/job-board/acme" =>
                { "jobs" => [{ "id" => ID, "title" => "Engineer", "descriptionPlain" => long_text }] } }

    assert_equal ["Ashby", "acme", ID], find("https://board.test/1", replies)
    assert_equal ["the page", "https://www.acme.test/1"], find_page("https://www.acme.test/1", replies.merge("https://www.acme.test/1" => page))
  end

  def find_page(url, replies) = find(url, replies).then { |label, page, _| [label, page.url] }
end
