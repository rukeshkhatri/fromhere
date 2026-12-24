require_relative "test_helper"

# One test for every line of the tables in test/tables.
class TablesTest < Minitest::Test
  Helpers.table("post").each do |answers, sentence|
    define_method("test_post: #{sentence}") do
      answers.each { |code, answer| assert_equal answer, summary(Fromhere::Rules::Post, job(text: sentence), code), "for #{country(code)}" }
    end
  end

  Helpers.table("form").each do |answers, line|
    label, choices = line.match(/\A(.*?)(?: \[(.*)\])?\z/).captures
    define_method("test_form: #{line}") do
      form = [question(label, options: choices.to_s.split(" / "))]

      answers.each { |code, answer| assert_equal answer, summary(Fromhere::Rules::Form, job(questions: form), code), "for #{country(code)}" }
    end
  end

  Helpers.table("location").each do |answers, location|
    define_method("test_location: #{location}") do
      answers.each { |code, answer| assert_equal answer, verdict(job(locations: [location]), code).answer.to_s, "for #{country(code)}" }
    end
  end

  private

  # The strictest answer among everything the rules find.
  def summary(rules, job, code)
    answers = rules.new(job, country(code)).reasons.map(&:answer)
    (%i[no maybe yes hint].find { |answer| answers.include?(answer) } || :none).to_s
  end
end
