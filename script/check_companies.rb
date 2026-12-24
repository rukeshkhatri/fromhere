# Prints the companies in data/companies.tsv whose hiring page doesn't answer any more.
#
#   ruby script/check_companies.rb [NAME...]
require_relative "../lib/fromhere"

rows = Fromhere::Data.rows("companies")
rows.select! { |row| ARGV.include?(row.last) } if ARGV.any?
queue = Queue.new
rows.each { |row| queue << row }
queue.close

http = Fromhere::HTTP.new
workers = Array.new(8) do
  Thread.new do
    while (system, board, name = queue.pop)
      begin
        jobs = Fromhere::SYSTEMS.fetch(system).new(board, http).jobs
        puts "#{name}: #{jobs.size} jobs" if ARGV.any?
      rescue Fromhere::Error, *Fromhere::SURPRISES => e
        puts "#{name} (#{system}, #{board}): #{e.message}"
      end
    end
  end
end
workers.each(&:join)
