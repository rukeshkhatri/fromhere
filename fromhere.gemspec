require_relative "lib/fromhere/version"

Gem::Specification.new do |spec|
  spec.name = "fromhere"
  spec.version = Fromhere::VERSION
  spec.authors = ["Rukesh Khatri"]
  spec.summary = "Tells you whether a remote job is really open to people in your country"
  spec.description = "Reads the employer's own job post and the required questions of its application form, and answers yes, no " \
                     "or maybe for the country you live in, with the lines that say so. Works with Ashby, BambooHR, Greenhouse, " \
                     "Lever, Recruitee, Rippling, SmartRecruiters, Workable and most other job pages."
  spec.homepage = "https://github.com/rukeshkhatri/fromhere"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata = {
    "source_code_uri" => spec.homepage,
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "bug_tracker_uri" => "#{spec.homepage}/issues",
    "rubygems_mfa_required" => "true"
  }

  spec.files = Dir["lib/**/*.rb", "data/*", "exe/*", "README.md", "CHANGELOG.md", "LICENSE.txt"]
  spec.bindir = "exe"
  spec.executables = ["fromhere"]
end
