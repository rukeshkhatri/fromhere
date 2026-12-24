require_relative "test_helper"

class HuntTest < Minitest::Test
  # The board's copy says less than the employer's post.
  def copy(**fields) = job(company: "Acme Labs, Inc.", title: "Senior Engineer (Remote)", text: long_text, copy: true, **fields)

  def posting(id, title, text = "<p>#{long_text}</p><p>Apply!</p>")
    { "id" => id, "title" => title, "location" => { "name" => "Remote" }, "content" => text }
  end

  def hunt(copy, board, *postings)
    api = "https://boards-api.greenhouse.io/v1/boards/#{board}/jobs"
    replies = postings.to_h { |data| ["#{api}/#{data['id']}?questions=true", data] }
    source, id = Fromhere::Hunt.new(copy, FakeHTTP.new(replies.merge("#{api}?content=true" => { "jobs" => postings }))).find
    source && [source.class.label, source.board, id]
  end

  def test_the_same_title_and_text
    postings = [posting(1, "Engineer"), posting(2, "Engineer, Senior")]

    assert_equal %w[Greenhouse acmelabs 2], hunt(copy, "acmelabs", *postings)
    assert_equal %w[Greenhouse acme-labs 2], hunt(copy, "acme-labs", *postings)
  end

  def test_another_company_with_that_name
    assert_nil hunt(copy, "acmelabs", posting(2, "Senior Engineer", long_text("juggle")))
  end

  def test_another_job_with_the_same_lines_about_the_company
    about = "Acme Labs makes tools that people all over the world like to use."
    ours = copy(text: [about, "You write the software that runs our newest machines every day.", "You talk to customers about what they need from the software."].join("\n"))
    theirs = [about, "You sell our newest machines to the biggest hospitals around.", "You travel to customers and show them everything that is new."].join("<br>")

    assert_nil hunt(ours, "acmelabs", posting(2, "Senior Engineer (Sales)", theirs))
  end

  def test_a_title_that_is_there_twice
    assert_nil hunt(copy, "acmelabs", posting(1, "Senior Engineer"), posting(2, "Senior Engineer"))
  end

  def test_a_name_from_the_list_of_companies
    assert_equal %w[Greenhouse 8thlightrebuild 1], hunt(copy(company: "8th Light"), "8thlightrebuild", posting(1, "Senior Engineer"))
  end

  def test_never_guesses_on_workable
    asked = [copy, copy(company: "Netguru")].map do |job|
      http = FakeHTTP.new({})
      Fromhere::Hunt.new(job, http).find
      http.asked.grep(/workable/)
    end

    assert_equal [[], ["https://apply.workable.com/api/v1/widget/accounts/netguru?details=true"]], asked
  end

  def test_no_company
    assert_nil hunt(copy(company: nil), "acmelabs", posting(1, "Senior Engineer"))
  end
end
