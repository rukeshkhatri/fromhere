require_relative "hunt"
require_relative "source"

module Fromhere
  # Finds the employer's own job post behind a link. Job boards and company sites mostly point to a hiring system, and only
  # the post there can be trusted: copies lose the location and never show the form.
  class Link
    # id is nil for a whole hiring page.
    Found = Struct.new(:source, :id)

    ADDRESS = %r{(?:https?:)?//[^\s"'<>\\)]+}
    APPLY = %r{<a\b[^>]*\bhref="([^"]+)"[^>]*>(?:(?!</a>).)*\bapply\b}mi
    # Buttons that lead to the job board itself: "Sign up to apply", "Auto-apply".
    BOARD_LINK = %r{\A(?!https?:|/)|\b(?:sign|log)[-_]?(?:in|up)\b|\b(?:register|account|join|premium|subscribe)\b|auto-?apply}i

    def initialize(url, http = HTTP.new)
      @url = url
      @http = http
    end

    def find
      on_a_system(@url) || behind(@http.get(@url))
    end

    private

    def on_a_system(url)
      SYSTEMS.each_value do |system|
        board, id = system.locate(url)
        return Found.new(system.new(board, @http), id) if board
      end
      nil
    end

    def behind(page)
      found = on_a_system(page.url) || embedded(page)
      return found if found

      links = links_in(page.body)
      jobs = links.select(&:id)
      return jobs.first if jobs.one?

      apply = links_in(page.body.scan(APPLY).join(" ")).select(&:id)
      return apply.first if apply.one?

      here = Sources::Page.new(page, @http)
      boards = links.uniq { |link| [link.source.class, link.source.board] }
      return Found.new(boards.first.source) if boards.one? && !here.described

      applying(page) || original(here) || Found.new(here, page.url)
    end

    # Where an "Apply" link leads, when that's a job on another site.
    def applying(page)
      links = page.body.scan(APPLY).flatten.uniq.grep_v(BOARD_LINK)
      links.first(2).each do |link|
        there = @http.get(URI.join(page.url, CGI.unescapeHTML(link)).to_s)
        next if URI(there.url).host == URI(page.url).host

        found = on_a_system(there.url) || embedded(there)
        return found if found&.id

        post = Sources::Page.new(there, @http)
        return Found.new(post, there.url) if post.described
      rescue Error, URI::Error
        next
      end
      nil
    end

    # Many job boards don't link to the employer's post at all.
    def original(here)
      copy = here.job
      source, id = Hunt.new(copy, @http).find if copy.copy
      source && Found.new(source, id)
    end

    # Company sites that show a Greenhouse or Ashby job in their own page keep its id in the address.
    def embedded(page)
      system, id = case "#{@url} #{page.url}"
                   when /[?&]gh_jid=(\d+)/ then [Sources::Greenhouse, $1]
                   when /[?&]ashby_jid=([0-9a-f-]{36})/ then [Sources::Ashby, $1]
                   end
      return unless system

      board = links_in(page.body).map(&:source).grep(system).first&.board || URI(page.url).host.split(".")[-2]
      Found.new(system.new(board, @http), id)
    end

    def links_in(html)
      html = CGI.unescapeHTML(html).gsub("\\/", "/").gsub(/%3A/i, ":").gsub(/%2F/i, "/")
      html.scan(ADDRESS).uniq.filter_map { |address| on_a_system(address) }.uniq { |link| [link.source.class, link.source.board, link.id] }
    end
  end
end
