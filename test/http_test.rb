require_relative "test_helper"
require "socket"

# Talks to a tiny web server on this computer.
class HTTPTest < Minitest::Test
  def setup
    @server = TCPServer.new("127.0.0.1", 0)
    @base = "http://127.0.0.1:#{@server.addr[1]}"
    @replies = Hash.new { |_, path| [404, {}, path] }
    @connections = 0
    @requests = 0
    @busy = 0
    @thread = Thread.new { loop { serve(@server.accept) } }
    @http = Fromhere::HTTP.new
    @http.define_singleton_method(:sleep) { |_seconds| nil }
  end

  def teardown
    @thread.kill
    @server.close
  end

  def serve(client)
    @connections += 1
    Thread.new do
      while (path = client.gets&.split&.at(1))
        length = 0
        while (line = client.gets.chomp) && !line.empty?
          length = line[/\d+/].to_i if line.start_with?("Content-Length")
        end
        client.read(length)
        @requests += 1
        status, headers, body = path == "/busy" && (@busy += 1) < 3 ? [429, {}, ""] : @replies[path]
        client.write("HTTP/1.1 #{status} X\r\n#{headers.map { |name, value| "#{name}: #{value}\r\n" }.join}Content-Length: #{body.bytesize}\r\n\r\n#{body}")
      end
    end
  end

  def test_json_over_one_connection
    @replies["/a"] = [200, {}, '{"title":"Entwickler für Köln"}']

    3.times { assert_equal({ "title" => "Entwickler für Köln" }, @http.json("#{@base}/a")) }
    assert_equal({ "title" => "Entwickler für Köln" }, @http.post_json("#{@base}/a", { id: 1 }))
    assert_equal 1, @connections
  end

  def test_redirects
    @replies["/old"] = [302, { "Location" => "/new" }, ""]
    @replies["/new"] = [200, {}, "here"]
    @replies["/loop"] = [302, { "Location" => "/loop" }, ""]
    @replies["/accents"] = [302, { "Location" => "/für" }, ""]
    @replies["/f%C3%BCr"] = [200, {}, "hier"]

    assert_equal ["#{@base}/new", "here"], @http.get("#{@base}/old").to_a
    assert_equal ["#{@base}/f%C3%BCr", "hier"], @http.get("#{@base}/accents").to_a
    assert_match "redirects too many times", assert_raises(Fromhere::Error) { @http.get("#{@base}/loop") }.message
  end

  def test_waits_when_asked_to_slow_down
    @replies["/busy"] = [200, {}, "{}"]

    assert_empty @http.json("#{@base}/busy")
  end

  def test_leaves_a_site_alone_that_keeps_refusing
    @replies["/full"] = [429, {}, ""]

    2.times { assert_raises(Fromhere::TooManyRequests) { @http.json("#{@base}/full") } }
    assert_equal 4, @requests
  end

  def test_errors_in_plain_words
    @replies["/page"] = [200, {}, "<html>"]
    @replies["/down"] = [500, {}, ""]
    @replies["/shut"] = [403, {}, ""]
    @replies["/lost"] = [302, { "Location" => "http://[" }, ""]

    assert_raises(Fromhere::NotFound) { @http.json("#{@base}/gone") }
    { "#{@base}/page" => "isn't JSON", "#{@base}/down" => "answered 500", "#{@base}/shut" => "doesn't let programs read",
      "#{@base}/lost" => "not a web address", "ftp://acme.test" => "not a web address", "http://no spaces" => "not a web address" }
      .each { |url, message| assert_match message, assert_raises(Fromhere::Error) { @http.json(url) }.message }
  end
end
