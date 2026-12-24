require_relative "test_helper"

class PlacesTest < Minitest::Test
  def codes(text, **) = places(text, **).flat_map(&:codes).uniq

  def test_finds_countries_regions_states_and_cities
    assert_equal %w[Europe Canada], places("Remote - Europe or Canada").map(&:text)
    assert_equal %w[US], codes("Austin, Texas")
    assert_equal %w[NP], codes("Kathmandu")
    assert_equal %w[DE], codes("München, Deutschland")
    assert_equal %w[TR], codes("Türkiye")
    assert_equal %w[KR], codes("South Korea")
  end

  def test_needs_capital_letters
    assert_empty places("contact us, it is a turkey sandwich")
    assert_equal %w[US], codes("contact US")
  end

  def test_common_words_are_no_places
    assert_empty places("Mobile Engineer for a Nice Reading app, Best in class")
    assert_empty places("Engineer, AI")
    assert_empty places("Manager, IT")
  end

  def test_two_letter_codes
    assert_equal %w[US], codes("Austin, TX")
    assert_equal %w[CA], codes("Toronto, ON")
    assert_equal %w[DE], codes("Berlin (DE)", codes: true)
    assert_equal %w[IT], codes("Milano (IT)", codes: true)
  end

  def test_the_same_name_in_two_countries
    assert_equal %w[GB], codes("London")
    assert_equal %w[CA], codes("London, Ontario")
    assert_equal %w[US], codes("Paris, TX")
    assert_equal %w[US], codes("Florida; Georgia; Texas")
    assert_equal %w[GE], codes("Georgia (country), Tbilisi")
  end

  def test_regions
    assert_includes codes("Europe"), "NO"
    refute_includes codes("EU"), "NO"
    assert_includes codes("Latam"), "MX"
    assert_includes codes("APAC"), "NP"
  end

  def test_regions_that_employers_draw_differently
    assert_equal :maybe, Fromhere::Places.answer(places("Europe"), country("TR"))
    assert_equal :yes, Fromhere::Places.answer(places("Middle East"), country("TR"))
  end

  def test_a_region_narrowed_down_to_countries
    assert_equal %w[JP SG], codes("Asia (Japan, Singapore)")
    assert_equal %w[AU], codes("APAC - Australia")
    assert_equal %w[Africa Morocco], places("Africa (incl. Morocco)").map(&:text)
  end

  def test_people
    assert_equal %w[CA], Fromhere::Places.people("Canadian residents").flat_map(&:codes)
  end

  def test_mentioned_agrees_with_in
    sentences = Helpers.table("post").map(&:last)
    sentences.each { |sentence| assert_operator Fromhere::Places, :mentioned?, sentence if places(sentence).any? }
  end
end
