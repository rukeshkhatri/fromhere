require_relative "test_helper"

class CacheTest < Minitest::Test
  def setup = @folder = Dir.mktmpdir
  def teardown = FileUtils.remove_entry(@folder)

  def cache(**) = Fromhere::Cache.new(@folder, **)
  def jobs = [job(title: "Ingénieur", locations: ["Remote"], questions: [question("Where?", options: ["Here"])]), job(questions: nil)]

  def test_gives_back_what_was_saved
    cache.fetch("Ashby-acme") { jobs }

    assert_equal jobs, cache.fetch("Ashby-acme") { flunk }
  end

  def test_forgets_after_a_few_hours
    cache.fetch("Ashby-acme") { jobs }
    old = Time.now - (Fromhere::Cache::HOURS * 3600) - 1
    Dir["#{@folder}/*"].each { |file| File.utime(old, old, file) }

    assert_empty(cache.fetch("Ashby-acme") { [] })
  end

  def test_a_broken_file_is_replaced
    File.write("#{@folder}/Ashby-acme.json.gz", "not gzip")

    assert_equal(jobs, cache.fetch("Ashby-acme") { jobs })
    assert_equal(jobs, cache.fetch("Ashby-acme") { flunk })
  end

  def test_names_cannot_leave_the_folder
    cache.fetch("../x/y") { jobs }

    assert_equal [".._x_y.json.gz"], Dir.children(@folder)
  end

  def test_folder
    assert_equal "/tmp/cache/fromhere", Fromhere::Cache.folder("XDG_CACHE_HOME" => "/tmp/cache")
    assert_equal File.join(Dir.home, ".cache/fromhere"), Fromhere::Cache.folder({})
  end
end
