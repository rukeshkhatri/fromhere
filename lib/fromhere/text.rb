require "cgi/escape"

module Fromhere
  module Text
    UNACCENTED = "łŁøØđĐıßæÆœŒ".freeze
    PLAIN = "lLoOdDisaAoO".freeze

    ENTITIES = { "nbsp" => " ", "rsquo" => "’", "lsquo" => "‘", "ldquo" => "“", "rdquo" => "”", "ndash" => "–",
                 "mdash" => "—", "hellip" => "…", "bull" => "•", "middot" => "·", "eacute" => "é", "atilde" => "ã",
                 "uuml" => "ü", "ouml" => "ö", "auml" => "ä", "oacute" => "ó", "iacute" => "í", "aacute" => "á",
                 "ccedil" => "ç", "ntilde" => "ñ" }.freeze

    module_function

    # "Türkiye" => "turkiye", "Asia-Pacific" => "asia pacific", "D.C." => "dc"
    def fold(string)
      string = string.to_s
      return string.downcase if string.match?(/\A[A-Za-z]+\z/)

      string = string.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").tr(UNACCENTED, PLAIN) unless string.ascii_only?
      string.downcase.gsub(/[.'’]/, "").gsub(/[\s\-‑–]+/, " ").strip
    end

    # HTML to readable text, one line per paragraph or list item.
    def from_html(html)
      html = CGI.unescapeHTML(html.to_s) if html.to_s.match?(/\A\s*&lt;/)
      text = html.to_s.gsub(%r{<(script|style)\b.*?</\1>}mi, " ")
                 .gsub(%r{<(?:br|li|/?p|/?div|/?h\d|/?ul|/?ol|/?tr|/?section)\b[^>]*>}i, "\n")
                 .gsub(/<[^>]*>/, "")
      tidy(CGI.unescapeHTML(text.gsub(/&(\w+);/) { ENTITIES.fetch($1, $&) }))
    end

    def tidy(string)
      string.to_s.gsub(/[[:blank:]\u200b\ufeff]+/, " ").gsub(/ ?\r?\n ?/, "\n").gsub(/\n{2,}/, "\n").strip
    end

    # A full stop ends a sentence, except after "U.S." or "St." and before a small letter.
    STARTS = /(?:We|You|Our|The|This|These|If|In|It|Please|All|As|For|To|Must|Applicants|Candidates|However|Unfortunately)\b/
    STOP = /(?<=[.!?])(?<!\p{Lu}\.\p{Lu}\.)(?<!\bSt\.)\s+(?![\p{Ll}(])|(?<=\p{Lu}\.\p{Lu}\.)\s+(?=#{STARTS})|\n+/

    # Sentences and list items, without the bullets.
    def sentences(text)
      text.to_s.split(STOP).map { |line| line.sub(/\A(?:[^\p{L}\p{N}(+-]|-\s)+/, "").strip }.reject(&:empty?)
    end

    COMMON = /\A(?:the|and|to|of|you|we|with|our|for|your)\z/i

    # Is at least every 15th word one of the most common English ones? In English posts it's about every fifth.
    def english?(text)
      words = text.to_s.scan(/\p{L}+/)
      words.grep(COMMON).size * 15 >= words.size
    end

    # Cuts a long line down to max characters. near is the part that has to stay readable.
    def shorten(string, near: nil, max: 140)
      string = string.gsub(/\s+/, " ").strip
      return string if string.length <= max

      start = (near && string.index(near[0, 20])) || 0
      string = "…#{string[start..]}" if start + near.to_s.length > max
      string.length > max ? "#{string[0, max].rpartition(' ').first}…" : string
    end
  end
end
