$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "minitest/autorun"
require "tmpdir"
require "stringio"
require "fromhere"
require "fromhere/cli"

module Helpers
  def country(code) = Fromhere::Country[code]
  def places(text, **) = Fromhere::Places.in(text, **)

  def job(**fields)
    Fromhere::Job.new(id: "1", title: "Engineer", company: "Acme", url: "https://acme.test/jobs/1", locations: [], text: "", questions: [], **fields)
  end

  def question(label, options: [], required: true) = Fromhere::Question.new(label: label, required: required, options: options)
  def verdict(job, code) = Fromhere::Judge.new(job, country(code)).verdict

  # Enough words to pass for a job post.
  def long_text(word = "work") = "We look after customers and #{word} with the team every day. " * 8

  # The lines of test/tables/<name>.txt as [{"NP" => "no"}, "You must be ..."].
  def self.table(name)
    lines = File.readlines(File.join(__dir__, "tables", "#{name}.txt"), chomp: true)
    lines.reject { |line| line.empty? || line.start_with?("#") }.map do |line|
      answers, text = line.split(" | ", 2)
      [answers.split.to_h { |pair| pair.split("=") }, text]
    end
  end
end

# Answers from a list of saved replies instead of the network.
class FakeHTTP
  attr_reader :asked

  def initialize(replies)
    @replies = replies
    @asked = []
  end

  def json(url) = reply(url)
  def post_json(url, _payload) = reply(url)

  def get(url)
    body = reply(url)
    body.is_a?(Array) ? Fromhere::HTTP::Page.new(*body) : Fromhere::HTTP::Page.new(url, body)
  end

  private

  def reply(url)
    @asked << url
    reply = @replies.fetch(url) { raise Fromhere::NotFound, "nothing saved for #{url}" }
    reply.is_a?(Exception) ? raise(reply) : reply
  end
end

class Minitest::Test
  include Helpers
end
