require "fileutils"
require "json"
require "zlib"
require_relative "job"

module Fromhere
  # Keeps the job lists of a scan for a few hours, so the next scan doesn't download them all again.
  class Cache
    HOURS = 6

    def self.folder(env = ENV) = File.join(env.fetch("XDG_CACHE_HOME") { File.join(Dir.home, ".cache") }, "fromhere")

    def initialize(folder = Cache.folder, fresh: false)
      @folder = folder
      @fresh = fresh
    end

    # The saved jobs under this name, or else the ones from the block.
    def fetch(name)
      file = File.join(@folder, "#{name.gsub(/[^\w.-]/, '_')}.json.gz")
      saved = read(file) unless @fresh
      saved || yield.tap { |jobs| write(file, jobs) }
    end

    private

    def read(file)
      return unless File.exist?(file) && Time.now - File.mtime(file) < HOURS * 3600

      JSON.parse(Zlib.gunzip(File.binread(file)), symbolize_names: true).map do |job|
        questions = job[:questions]&.map { |question| Question.new(**question) }
        Job.new(**job, questions: questions)
      end
    rescue SystemCallError, Zlib::Error, JSON::ParserError, ArgumentError
      nil
    end

    # Written under another name first, so that a scan stopped halfway leaves no broken file.
    def write(file, jobs)
      FileUtils.mkdir_p(@folder)
      data = jobs.map { |job| job.to_h.merge(questions: job.questions&.map(&:to_h)) }
      File.binwrite("#{file}.new", Zlib.gzip(JSON.generate(data)))
      File.rename("#{file}.new", file)
    rescue SystemCallError
      nil
    end
  end
end
