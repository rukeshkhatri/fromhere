require_relative "test_helper"

class TimeZonesTest < Minitest::Test
  def range(text) = Fromhere::TimeZones.find(text)&.range

  def test_ranges
    assert_equal(-6..3, range("based within UTC-6 to UTC+3"))
    assert_equal(-5..3, range("in a country within -5 / +3 UTC"))
    assert_equal(-3..5, range("within 4h of UTC+1"))
    assert_equal(-2..3, range("within two hours of London"))
    assert_equal(-1..4, range("CET ±2"))
    assert_equal(-8..-7, range("in the Pacific time zone"))
    assert_equal(-6..-4, range("the Eastern or Central time zones"))
  end

  def test_half_hours
    assert_equal 5.75, Fromhere::TimeZones.hours("+5:45")
    assert_equal(-3.5, Fromhere::TimeZones.hours("−3:30"))
    assert_equal 5.5, Fromhere::TimeZones.hours("+0530")
  end

  def test_other_talk_of_places_and_hours
    assert_nil range("our Eastern Europe team")
    assert_nil range("Middle Eastern time zones")
    assert_nil range("a 4 hour interview in London")
  end

  def test_a_country_with_many_time_zones_only_partly_fits
    eastern = Fromhere::TimeZones.find("the Eastern time zone")

    assert_equal :maybe, eastern.answer(country("US"))
    assert_equal :no, eastern.answer(country("NP"))
  end

  def test_shared_clocks
    assert_equal :yes, Fromhere::TimeZones.shared(places("Europe"), country("ZA"))
    assert_equal :no, Fromhere::TimeZones.shared(places("Americas"), country("GB"))
  end
end
