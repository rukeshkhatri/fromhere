require_relative "test_helper"

class JudgeTest < Minitest::Test
  US_FORM = "Are you legally authorized to work in the United States?".freeze

  def about(verdict) = verdict.reasons.map { |reason| [reason.answer, reason.from, reason.about] }

  def test_the_form_beats_a_worldwide_location
    result = verdict(job(locations: ["Remote, Worldwide"], questions: [question(US_FORM)]), "NP")

    assert_equal :no, result.answer
    assert_equal [%i[no form permit]], about(result)
    assert_equal US_FORM, result.reasons.first.quote
  end

  def test_only_required_questions_count
    result = verdict(job(locations: ["Remote, Worldwide"], questions: [question(US_FORM, required: false)]), "NP")

    assert_equal :yes, result.answer
  end

  def test_nothing_said
    result = verdict(job(locations: ["Remote"], text: "Join our team."), "NP")

    assert_equal :maybe, result.answer
    assert_empty result.reasons
  end

  def test_the_country_the_system_files_a_job_under_is_only_a_hint
    result = verdict(job(locations: ["Remote"], filed: "United States"), "NP")

    assert_equal :maybe, result.answer
    assert_equal([%i[location filed]], result.hints.map { |hint| [hint.from, hint.about] })
    assert_empty verdict(job(locations: ["Remote"], filed: "Anywhere"), "NP").hints
  end

  def test_the_post_can_open_a_job_wider_than_its_location
    invited = job(locations: ["London"], workplace: "remote", text: "This role is open to candidates based in the UK and Nepal.")
    required = job(locations: ["Ireland"], workplace: "remote", text: "This role requires you to be based in EMEA.")

    assert_equal :yes, verdict(invited, "NP").answer
    assert_equal :maybe, verdict(required, "DE").answer
  end

  def test_a_form_can_open_a_job_wider_than_an_office_but_not_than_a_remote_region
    form = [question("Are you currently based in Latin America?")]

    assert_equal :yes, verdict(job(locations: ["Santo Domingo"], workplace: "remote", questions: form), "MX").answer
    assert_equal :maybe, verdict(job(locations: ["Remote - Colombia"], questions: form), "MX").answer
  end

  def test_a_permit_never_opens_a_job
    result = verdict(job(locations: ["Remote - Germany"], text: "You must be authorized to work in the US or Germany."), "US")

    assert_equal :no, result.answer
  end

  def test_a_form_that_asks_about_two_countries_is_fine_with_either
    form = [question(US_FORM), question("Are you legally authorized to work in Canada?")]

    assert_equal :yes, verdict(job(locations: ["Remote"], questions: form), "CA").answer
    assert_equal :no, verdict(job(locations: ["Remote"], questions: form), "NP").answer
  end

  def test_lines_that_disagree
    result = verdict(job(locations: ["Remote - Nepal"], text: "You must be based in the United States."), "NP")

    assert_equal :maybe, result.answer
    assert_equal %i[yes no], result.reasons.map(&:answer)
  end

  def test_a_form_question_that_makes_no_sense_for_the_location
    form = [question("Are you currently based in the United States or Canada?")]

    assert_equal :maybe, verdict(job(locations: ["Remote (APAC)"], questions: form), "AU").answer
    assert_equal :no, verdict(job(locations: ["Remote, Worldwide"], questions: form), "AU").answer
  end

  def test_an_exclusion_beats_everything
    result = verdict(job(locations: ["Remote, Worldwide"], text: "We are unable to consider applications from candidates based in France."), "FR")

    assert_equal :no, result.answer
    assert_equal :excluded, result.reasons.first.about
  end

  def test_a_title_that_names_other_countries
    result = verdict(job(title: "Account Executive (Japan)", locations: ["Remote, APAC"]), "NP")

    assert_equal :maybe, result.answer
    assert_equal :no, verdict(job(title: "Account Executive (Japan)", locations: ["Remote"]), "NP").answer
    assert_equal :yes, verdict(job(title: "Account Executive (Japan)", locations: ["Remote - Nepal"]), "NP").answer
  end

  def test_offices
    office = verdict(job(locations: ["Kathmandu"], workplace: "hybrid"), "NP")
    silent = verdict(job(locations: ["Kathmandu"]), "NP")

    assert_equal [%i[no location office]], about(office)
    assert_equal [%i[no location not_remote]], about(silent)
  end

  def test_what_the_post_says_about_the_workplace
    {
      "This is a fully remote role." => :yes,
      "This role can be remote, or based in our Kathmandu office." => :yes,
      "You will spend three days a week in our office." => :no,
      "This is a hybrid role with some remote work." => :no,
      "This is not a remote role." => :no
    }.each { |text, answer| assert_equal answer, verdict(job(locations: ["Kathmandu"], text: text), "NP").answer, text }
  end
end
