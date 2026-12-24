require_relative "test_helper"

class CountryTest < Minitest::Test
  def teardown = ENV.delete("TZ")

  def test_find
    ["NP", "np", "Nepal", " nepal "].each { |query| assert_equal "NP", Fromhere::Country.find(query).code }
    assert_equal "GB", Fromhere::Country.find("UK").code
    assert_equal "US", Fromhere::Country.find("united states").code
    assert_equal "CI", Fromhere::Country.find("Côte d'Ivoire").code
    assert_nil Fromhere::Country.find("Atlantis")
  end

  def test_here_goes_by_the_clock
    { "Asia/Kathmandu" => "NP", "Asia/Katmandu" => "NP", ":Europe/Berlin" => "DE", "America/Chicago" => "US", "UTC" => nil }.each do |zone, code|
      ENV["TZ"] = zone
      code ? assert_equal(code, Fromhere::Country.here&.code, zone) : assert_nil(Fromhere::Country.here)
    end
  end

  def test_hours_from_utc
    assert_equal [5.75], country("NP").offsets
    assert_equal [1.0, 2.0], country("DE").offsets
  end
end
