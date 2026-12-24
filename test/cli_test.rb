require_relative "test_helper"

class CLITest < Minitest::Test
  FORM = [{ "label" => "Are you authorized to work in the US?", "required" => true, "fields" => [] }].freeze

  def self.posting(id, title, location, **more)
    { "id" => id, "title" => title, "company_name" => "Acme", "absolute_url" => "https://acme.test/#{id}", "location" => { "name" => location }, "content" => "" }
      .merge(more.transform_keys(&:to_s))
  end

  API = "https://boards-api.greenhouse.io/v1/boards/acme/jobs".freeze
  OPEN = posting(1, "Ruby Engineer", "Remote, Worldwide")
  UNCLEAR = posting(2, "Designer", "Remote", content: "Works with Ruby people.")
  CLOSED = posting(3, "Ruby Writer", "Remote, Worldwide", questions: FORM)
  REPLIES = {
    "#{API}?content=true" => { "jobs" => [UNCLEAR, CLOSED.except("questions"), OPEN] },
    "#{API}/1?questions=true" => OPEN, "#{API}/2?questions=true" => UNCLEAR, "#{API}/3?questions=true" => CLOSED,
    "https://board.test/1" => "<title>Remote Engineer at Acme - Some Board</title><body>#{'We look after customers with the team. ' * 9}",
    "#{API}/4?questions=true" => ["not what it was"], "https://boards-api.greenhouse.io/v1/boards/idle/jobs?content=true" => { "jobs" => [] }
  }.freeze

  def setup = @folder = Dir.mktmpdir
  def teardown = FileUtils.remove_entry(@folder)

  # Returns the exit status, what was printed, and what went to the error output.
  def run_cli(*args, env: {}, companies: [%w[greenhouse acme Acme]], http: FakeHTTP.new(REPLIES))
    out, err = StringIO.new, StringIO.new
    env = { "FROMHERE_COUNTRY" => "Nepal", "XDG_CACHE_HOME" => @folder }.merge(env)
    status = Fromhere::CLI.new(out: out, err: err, env: env, http: http, companies: companies).run(args)
    [status, out.string, err.string]
  end

  def link(id) = "https://boards.greenhouse.io/acme/jobs/#{id}"

  def test_one_job
    assert_equal [0, "✓ Yes · Ruby Engineer · Acme\n  Location: “Remote, Worldwide”\n  https://acme.test/1\n\n", ""], run_cli(link(1))

    status, out, = run_cli(link(3))

    assert_equal 1, status
    assert_match "✗ No · Ruby Writer · Acme\n  The form asks: “Are you authorized to work in the US?”", out

    status, out, = run_cli(link(2))

    assert_equal 2, status
    assert_match "? Maybe · Designer · Acme\n  Nothing says where you have to live.", out
  end

  def test_a_link_without_https
    assert_equal 0, run_cli("boards.greenhouse.io/acme/jobs/1").first
  end

  def test_several_jobs
    status, out, err = run_cli(link(3), link(1), link(9))

    assert_equal 0, status
    assert_equal ["✓ Yes · Ruby Engineer · Acme", "✗ No · Ruby Writer · Acme"], out.lines(chomp: true).grep(/\A\S/)
    assert_match "#{link(9)}: nothing saved", err
  end

  def test_a_job_that_cannot_be_read
    assert_equal 3, run_cli(link(9)).first

    status, out, err = run_cli(link(4))

    assert_equal [3, ""], [status, out]
    assert_match "#{link(4)}: I don't understand that page", err
  end

  def test_a_copy_on_a_job_board
    status, out, = run_cli("https://board.test/1")

    assert_equal 2, status
    assert_match "? Maybe · Engineer · Acme\n  Nothing says where you have to live.\n  This is a job board's copy.", out
  end

  def test_a_whole_hiring_page
    status, out, = run_cli("https://boards.greenhouse.io/acme")

    assert_equal 0, status
    assert_equal ["✓ Yes · Ruby Engineer · Acme", "? Maybe · Designer · Acme", "1 more isn't open to people in Nepal. Add --all to see why."],
                 out.lines(chomp: true).grep(/\A\S/)
    assert_match "✗ No · Ruby Writer", run_cli("https://boards.greenhouse.io/acme", "--all")[1]
    assert_equal [3, "", "https://boards.greenhouse.io/idle: no open jobs there\n"], run_cli("https://boards.greenhouse.io/idle")
  end

  def test_scan
    status, out, = run_cli("scan", "ruby", "engineer,", "ruby", "people")

    assert_equal 0, status
    assert_equal ["✓ Yes · Ruby Engineer · Acme", "? Maybe · Designer · Acme"], out.lines(chomp: true).grep(/\A\S/)
    assert_equal [1, "", "No open job mentions cobol or ada.\n"], run_cli("scan", "cobol,ada")
    assert_equal [1, "The 1 job found isn't open to people in Nepal. Add --all to see why.\n", ""], run_cli("scan", "ruby writer")
    assert_equal 3, run_cli("scan").first
  end

  def test_a_scan_with_companies_that_cannot_be_read
    gone = Array.new(8) { |number| ["greenhouse", "gone#{number}", "Gone #{number}"] }

    http = FakeHTTP.new(REPLIES.merge(gone.to_h { |_, board, _| ["#{API.sub('acme', board)}?content=true", Fromhere::Error.new("no answer")] }))
    readable = %w[greenhouse acme Acme]

    assert_equal "Couldn't read Gone 0, Gone 1, Gone 2, Gone 3, Gone 4, 3 more: no answer\n\n", run_cli("scan", "ruby", companies: [readable, *gone], http: http).last
    assert_equal "Couldn't read Gone 0, Gone 1: no answer\n\n", run_cli("scan", "ruby", companies: [readable, *gone.first(2)], http: http).last

    status, _, err = run_cli("scan", "ruby", companies: gone)

    assert_equal 3, status
    assert_match "fromhere: no hiring page could be read", err
  end

  def test_json
    data = JSON.parse(run_cli(link(3), "--json")[1])

    assert_equal ["no", "NP", "Ruby Writer", true], data.first.values_at("answer", "country", "title", "form_read")
    assert_equal({ "answer" => "no", "from" => "form", "about" => "permit", "quote" => "Are you authorized to work in the US?", "named" => false }, data.first["reasons"].first)
  end

  def test_where_you_live
    assert_equal 0, run_cli(link(3), "--from", "United States").first
    assert_equal 0, run_cli(link(3), env: { "FROMHERE_COUNTRY" => "us" }).first
    assert_equal [3, "", "fromhere: I don't know a country called Nepl (did you mean Nepal?)\n"], run_cli(link(1), "-f", "Nepl")
  end

  def test_a_guess_from_the_clock
    ENV["TZ"] = "Asia/Kathmandu"

    assert_match "Checking for Nepal, going by your clock.", run_cli(link(1), env: { "FROMHERE_COUNTRY" => "" }).last

    ENV["TZ"] = "UTC"

    assert_match "I can't tell where you live", run_cli(link(1), env: { "FROMHERE_COUNTRY" => "" }).last
  ensure
    ENV.delete("TZ")
  end

  def test_help_version_and_mistakes
    assert_match "fromhere LINK...", run_cli("--help")[1]
    assert_equal [0, "fromhere #{Fromhere::VERSION}\n", ""], run_cli("--version")
    assert_equal 3, run_cli.first
    assert_equal [3, "", "fromhere: ruby isn't a link. To search for jobs, use: fromhere scan ruby writer\n"], run_cli("ruby", "writer")
    assert_equal [3, "", "fromhere: invalid option: --bogus\n"], run_cli("--bogus")
  end
end
