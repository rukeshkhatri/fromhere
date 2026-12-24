require_relative "test_helper"

class SweepTest < Minitest::Test
  # A company whose jobs are given by hand. The form is only read by complete.
  class Acme < Fromhere::Source
    LISTS = Hash.new { |_, board| raise Fromhere::NotFound, "no such board: #{board}" }
    FORMS = {}

    def jobs = LISTS[board].map(&:dup)
    def complete(job) = job.tap { job.questions = FORMS.fetch(job.id) }
  end

  def setup
    Acme::LISTS["one"] = [job(id: "a", title: "Ruby Engineer", locations: ["Remote, Worldwide"], questions: nil),
                          job(id: "b", title: "Ruby Engineer", locations: ["Remote - US"], questions: nil),
                          job(id: "c", title: "Designer", text: "Works with Ruby on  Rails people.", locations: ["Remote, Worldwide"], questions: nil),
                          job(id: "d", title: "Rubyist", locations: ["Remote, Worldwide"], questions: nil)]
    Acme::FORMS.replace("a" => [], "c" => [question("Are you authorized to work in the US?")])
  end

  def sweep(boards = [[Acme, "one"]], **) = Fromhere::Sweep.new(boards, country("NP"), http: FakeHTTP.new({}), **)

  def answers(sweep) = sweep.verdicts.to_h { |verdict| [verdict.job.id, verdict.answer] }

  def test_reads_the_forms_of_jobs_that_look_open
    assert_equal({ "a" => :yes, "b" => :no, "c" => :no, "d" => :yes }, answers(sweep))
  end

  def test_words
    assert_equal %w[a b c], answers(sweep(words: ["ruby"])).keys.sort
    assert_equal %w[c], answers(sweep(words: ["ruby on rails", "elixir"])).keys
    assert_match Fromhere::Sweep.pattern(["c++"]), "We write C++ here"
  end

  def test_a_company_that_cannot_be_read
    sweep = sweep([[Acme, "one"], [Acme, "two", "Two Ltd"]])

    assert_equal 4, sweep.verdicts.size
    assert_equal [["Two Ltd", "no such board: two"]], sweep.failures
  end

  def test_a_company_with_unexpected_data
    Acme::LISTS["odd"] = [nil]

    assert_equal %w[Odd], sweep([[Acme, "one"], [Acme, "odd", "Odd"]]).tap(&:verdicts).failures.map(&:first)
  end

  def test_the_name_to_show
    assert_equal ["One Inc"], sweep([[Acme, "one", "One Inc"]]).verdicts.map { |verdict| verdict.job.company }.uniq
  end

  def test_progress
    steps = []
    Fromhere::Sweep.new([[Acme, "one"]], country("NP"), http: FakeHTTP.new({})) { |*step| steps << step }.verdicts

    assert_equal [[:lists, 1, 1], [:forms, 1, 3], [:forms, 2, 3], [:forms, 3, 3]], steps
  end

  def test_the_cache_saves_lists
    Dir.mktmpdir do |folder|
      2.times { assert_equal 4, sweep(cache: Fromhere::Cache.new(folder)).verdicts.size }
      Acme::LISTS["one"] = []

      assert_equal 4, sweep(cache: Fromhere::Cache.new(folder)).verdicts.size
      assert_equal 0, sweep(cache: Fromhere::Cache.new(folder, fresh: true)).verdicts.size
    end
  end
end
