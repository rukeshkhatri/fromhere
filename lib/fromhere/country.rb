require_relative "data"
require_relative "text"

module Fromhere
  # Names the tz database has replaced but computers still report.
  OLD_ZONES = {
    "Asia/Calcutta" => "Asia/Kolkata", "Asia/Katmandu" => "Asia/Kathmandu", "Asia/Saigon" => "Asia/Ho_Chi_Minh",
    "Asia/Rangoon" => "Asia/Yangon", "Asia/Dacca" => "Asia/Dhaka", "Europe/Kiev" => "Europe/Kyiv",
    "America/Buenos_Aires" => "America/Argentina/Buenos_Aires", "America/Indianapolis" => "America/Indiana/Indianapolis",
    "US/Eastern" => "America/New_York", "US/Central" => "America/Chicago", "US/Mountain" => "America/Denver",
    "US/Pacific" => "America/Los_Angeles", "Singapore" => "Asia/Singapore", "Turkey" => "Europe/Istanbul"
  }.freeze

  class Country
    attr_reader :code, :name, :offsets, :zones

    # offsets are the country's hours from UTC, summer time included: Nepal is [5.75], Germany is [1, 2].
    def initialize(code, name, offsets, zones)
      @code = code
      @name = name
      @offsets = offsets
      @zones = zones
    end

    def to_s = name

    class << self
      def all
        @all ||= Data.rows("countries").to_h do |code, name, offsets, zones|
          [code, new(code, name, offsets.split(",").map(&:to_f), zones.split(","))]
        end
      end

      def [](code) = all[code]

      # Accepts "NP", "nepal", "UK" or "united states".
      def find(query)
        code = query.to_s.strip.upcase
        return all[code] if all.key?(code)

        wanted = Text.fold(query)
        all.each_value.find { |country| Text.fold(country.name) == wanted } || by_alias(wanted)
      end

      # The country this computer's clock is set to, or nil.
      def here
        zone = ENV["TZ"].to_s.delete_prefix(":")
        zone = system_zone if zone.empty?
        zone = OLD_ZONES.fetch(zone, zone)
        all.each_value.find { |country| country.zones.include?(zone) }
      end

      private

      def by_alias(wanted)
        row = Data.rows("aliases").find { |name, _, kind| kind == "country" && Text.fold(name) == wanted }
        row && all[row[1]]
      end

      def system_zone
        return File.read("/etc/timezone").strip if File.file?("/etc/timezone")

        File.realpath("/etc/localtime")[%r{zoneinfo/(?:posix/)?(.+)\z}, 1].to_s
      rescue SystemCallError
        ""
      end
    end
  end
end
