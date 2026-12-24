# Rebuilds data/countries.tsv and data/cities.tsv.
#
#   ruby script/build_data.rb PATH_TO_GEONAMES
#
# PATH_TO_GEONAMES holds cities15000.txt and countryInfo.txt from https://download.geonames.org/export/dump/
# (CC BY 4.0). Time zones come from the system's copy of the public-domain tz database.
require "time"

geonames = ARGV.fetch(0)
zoneinfo = "/usr/share/zoneinfo"
data = File.expand_path("../data", __dir__)

def offsets(zone)
  ENV["TZ"] = zone
  year = Time.now.year
  [1, 7].map { |month| Time.new(year, month, 1).utc_offset / 3600.0 }
ensure
  ENV.delete("TZ")
end

zones = Hash.new { |hash, code| hash[code] = [] }
File.foreach("#{zoneinfo}/zone.tab") do |line|
  next if line.start_with?("#")

  code, _, zone = line.chomp.split("\t")
  zones[code] << zone
end

# zone.tab has no entry for Kosovo.
zones["XK"] << "Europe/Belgrade"

NAMES = {
  "CG" => "Congo", "CD" => "DR Congo", "CI" => "Ivory Coast", "CZ" => "Czechia", "MK" => "North Macedonia",
  "MM" => "Myanmar", "TL" => "Timor-Leste", "TR" => "Turkey", "VA" => "Vatican City", "PS" => "Palestine",
  "KR" => "South Korea", "KP" => "North Korea", "NL" => "Netherlands", "SZ" => "Eswatini", "CV" => "Cape Verde"
}.freeze

countries = File.readlines("#{geonames}/countryInfo.txt", chomp: true).reject { |line| line.start_with?("#") }
countries = countries.map { |line| line.split("\t") }.select { |row| zones.key?(row[0]) }

File.open("#{data}/countries.tsv", "w") do |file|
  countries.sort_by { |row| row[0] }.each do |row|
    code = row[0]
    hours = zones[code].flat_map { |zone| offsets(zone) }.uniq.sort
    hours = hours.map { |hour| hour == hour.to_i ? hour.to_i : hour }
    file.puts [code, NAMES.fetch(code, row[4]), hours.join(","), zones[code].join(",")].join("\t")
  end
end

# Cities whose names are mostly something else in a job post ("Mobile Engineer", "OTA updates").
WORDS = %w[Best Billings Cypress Delta Enterprise Erode Gama Hub Ica Independence Klein Kita Man Metro Mobile Nada Nice
           Nis Oral Ota Pasto Poa Reading Sale Shaping Split Stanley Surprise Tours Van Vista].freeze

capitals = countries.to_h { |row| [row[0], row[5]] }
cities = Hash.new { |hash, name| hash[name] = {} }
File.foreach("#{geonames}/cities15000.txt", chomp: true) do |line|
  row = line.split("\t")
  name, ascii, code, population = row[1], row[2], row[8], row[14].to_i
  next unless population >= 100_000 || row[7] == "PPLC" || capitals[code] == ascii
  next if name.match?(/\d/) || WORDS.include?(ascii)

  cities[ascii][code] = [cities[ascii][code].to_i, population].max
  cities[name][code] = cities[ascii][code] if name != ascii && name.match?(/\A[\p{Latin}\s.'-]+\z/)
end

# One line per name, countries ordered by the size of their city with that name.
File.open("#{data}/cities.tsv", "w") do |file|
  cities.sort.each do |name, codes|
    file.puts "#{name}\t#{codes.sort_by { |_, population| -population }.map(&:first).join(',')}"
  end
end

puts "#{countries.size} countries, #{cities.size} city names"
