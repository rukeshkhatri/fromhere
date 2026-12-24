require_relative "text"

module Fromhere
  # What one sentence says.
  #
  #   answer  :yes, :no or :maybe for the country being asked about, or :hint when the line is worth reading but
  #           decides nothing
  #   about   :home (where you must live), :permit (where you must be allowed to work), :zone (time zones), :part (only
  #           some of the country), :anywhere, :excluded, :office, :not_remote, :filed, :listed, :hours, :wish or :sponsor
  #   named   true when it names the country itself, not just a region around it
  #   near    the words that say so
  Finding = Struct.new(:answer, :about, :named, :near, keyword_init: true)

  # One line of evidence: a finding, and where it is written. from is :location, :title, :post or :form.
  Reason = Struct.new(:answer, :from, :about, :quote, :named, keyword_init: true) do
    def initialize(quote:, near: nil, **rest) = super(quote: Text.shorten(quote, near: near), **rest)

    def yes? = answer == :yes
    def no? = answer == :no
    def maybe? = answer == :maybe
    def hint? = answer == :hint
  end
end
