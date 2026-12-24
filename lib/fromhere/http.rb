require "json"
require "net/http"
require "socket"
require "uri"
require "zlib"
require_relative "version"

module Fromhere
  class Error < StandardError; end
  class NotFound < Error; end
  class TooManyRequests < Error; end

  # What goes wrong when a hiring system changes its answers.
  SURPRISES = [JSON::ParserError, KeyError, NoMethodError, TypeError].freeze

  # GET and POST with redirects, timeouts and a size limit. Threads can share it: each keeps its own connections open for
  # the next request to the same host.
  class HTTP
    AGENT = "fromhere/#{VERSION} (+https://rubygems.org/gems/fromhere)".freeze
    MAX_REDIRECTS = 5
    MAX_BYTES = 30_000_000
    UNREACHABLE = [SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError, Net::HTTPBadResponse, IOError,
                   Zlib::Error].freeze
    # Seconds to wait for a connection. When a connection request gets lost, asking again is faster than waiting.
    PATIENCE = [3, 5, 10].freeze
    # Seconds to pause when a site says "too many requests". If that doesn't help, the site is left alone for a while.
    PAUSES = [2, 5, 10].freeze
    REST = 60

    Page = Struct.new(:url, :body)

    def initialize = @resting = {}

    def json(url) = parse(get(url, accept: "application/json"))

    def post_json(url, payload)
      request = Net::HTTP::Post.new(uri(url), headers("application/json").merge("Content-Type" => "application/json"))
      request.body = JSON.generate(payload)
      parse(Page.new(url, perform(request).last))
    end

    # Follows redirects. The returned page has the final URL.
    def get(url, accept: "text/html,*/*")
      (MAX_REDIRECTS + 1).times do
        response, body = perform(Net::HTTP::Get.new(uri(url), headers(accept)))
        return Page.new(url, body) unless response.is_a?(Net::HTTPRedirection) && response["location"]

        url = uri(response["location"], from: url).to_s
      end
      raise Error, "#{uri(url).host} redirects too many times"
    end

    private

    def parse(page)
      JSON.parse(page.body)
    rescue JSON::ParserError
      raise Error, "#{uri(page.url).host} sent something that isn't JSON"
    end

    def uri(url, from: nil)
      ascii = url.to_s.strip.gsub(/[^[:ascii:]]/) { |letter| URI.encode_www_form_component(letter) }
      parsed = from ? URI.join(from, ascii) : URI.parse(ascii)
      raise Error, "not a web address: #{url}" unless parsed.is_a?(URI::HTTP) && parsed.host

      parsed
    rescue URI::Error
      raise Error, "not a web address: #{url}"
    end

    def headers(accept) = { "User-Agent" => AGENT, "Accept" => accept }

    def perform(request)
      host = request.uri.host
      raise TooManyRequests, "#{host} asks to slow down" if @resting.key?(host) && now < @resting[host]

      tries = 0
      begin
        fetch(request)
      rescue TooManyRequests
        unless (seconds = PAUSES[tries])
          @resting[host] = now + REST
          raise
        end

        tries += 1
        sleep(seconds + rand)
        retry
      end
    end

    def fetch(request)
      host = request.uri.host
      body = +""
      response = connection(request.uri).request(request) do |res|
        res.read_body do |chunk|
          body << chunk
          raise Error, "#{host} sent too much data" if body.bytesize > MAX_BYTES
        end
      end
      check(response, host)
      [response, body.force_encoding("UTF-8").scrub]
    rescue *UNREACHABLE => e
      drop(request.uri)
      raise Error, "can't reach #{host} (#{e.class.name.split('::').last})"
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    def connections = Thread.current[:fromhere_connections] ||= {}

    def connection(uri)
      connections[[uri.host, uri.port]] ||= connect(uri)
    end

    def drop(uri)
      connections.delete([uri.host, uri.port])&.finish
    rescue IOError
      nil
    end

    # IPv4 goes first: with half-working IPv6, Ruby would sit out the timeout on every connection.
    def connect(uri)
      failure = nil
      PATIENCE.each_with_index do |seconds, try|
        address = ipv4(uri.host) if try.even?
        return Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: seconds, read_timeout: 20,
                                                   keep_alive_timeout: 30, ipaddr: address)
      rescue *UNREACHABLE => e
        failure = e
      end
      raise failure
    end

    def ipv4(host)
      Addrinfo.getaddrinfo(host, nil, :INET, :STREAM).first&.ip_address
    rescue SocketError
      nil
    end

    def check(response, host)
      return if response.is_a?(Net::HTTPSuccess) || response.is_a?(Net::HTTPRedirection)
      raise NotFound, "it isn't there any more (#{host} says #{response.code})" if %w[404 410].include?(response.code)
      raise TooManyRequests, "#{host} asks to slow down" if response.code == "429"
      raise Error, "#{host} doesn't let programs read this page. Try the employer's own link" if %w[401 403 999].include?(response.code)

      raise Error, "#{host} answered #{response.code}"
    end
  end
end
