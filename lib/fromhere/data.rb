module Fromhere
  # Reads the tab-separated tables in data/.
  module Data
    DIR = File.expand_path("../../data", __dir__)

    def self.rows(name)
      File.foreach(File.join(DIR, "#{name}.tsv"), chomp: true, encoding: "UTF-8")
          .reject { |line| line.empty? || line.start_with?("#") }
          .map { |line| line.split("\t", -1) }
    end
  end
end
