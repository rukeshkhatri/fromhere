require_relative "test_helper"

class TextTest < Minitest::Test
  Text = Fromhere::Text

  def test_from_html
    assert_equal "Where\nEurope & Asia\nUSA – remote", Text.from_html("<h2>Where</h2><ul><li>Europe &amp; Asia</li><li>USA &ndash; remote</li></ul>")
    assert_equal "Remote", Text.from_html("&lt;p&gt;Remote&lt;/p&gt;")
    assert_equal "Remote", Text.from_html("<script>var place = 'US'</script>Remote")
  end

  def test_sentences
    assert_equal ["We hire in the U.S. and Canada.", "Apply now!"], Text.sentences("We hire in the U.S. and Canada. Apply now!")
    assert_equal ["You must live in the U.S.", "We offer more."], Text.sentences("You must live in the U.S. We offer more.")
    assert_equal ["Remote", "US only"], Text.sentences("• Remote\n- US only")
  end

  def test_shorten_keeps_the_part_that_matters
    long = "#{'We are growing fast and love our customers. ' * 5}You must be based in Spain."

    assert_equal "…You must be based in Spain.", Text.shorten(long, near: "You must be based in Spain")
    assert_operator Text.shorten(long).length, :<=, 141
    assert_equal "Short", Text.shorten(" Short ")
  end

  def test_english
    assert Text.english?("You will work with our team and talk to the people who use the product.")
    assert Text.english?("")
    refute Text.english?("Wir suchen eine Entwicklerin oder einen Entwickler für unser Team in Berlin.")
    refute Text.english?("クラウドインフラエンジニアを募集しています。")
  end
end
