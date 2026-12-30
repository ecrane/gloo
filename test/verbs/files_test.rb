require 'test_helper'
require 'tmpdir'

class FilesTest < BaseEngineTest

  def test_the_keyword
    assert_equal 'files', Gloo::Verbs::Files.keyword
  end

  def test_the_keyword_shortcut
    assert_equal 'fs', Gloo::Verbs::Files.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Files.doc_data
    assert_equal Gloo::Verbs::Files.keyword, data[:name]
    assert_equal Gloo::Verbs::Files.keyword_shortcut, data[:shortcut]
  end

  def test_showing_files
    @engine.parser.run 'load test'
    @engine.parser.run 'files'
    assert_equal 1, @engine.heap.it.value
  end

  def test_an_object_is_shown_by_its_full_path
    Dir.mktmpdir do |dir|
      cfg = File.join( dir, 'cfg.gloo' )
      sub = File.join( dir, 'sub.gloo' )
      File.write( cfg, "cfg [can] :\n  sub [can] :\n    x [int] : 1\n" )
      @engine.parser.run "load #{cfg}"
      @engine.parser.run "save cfg.sub to #{sub}"
      assert_equal [ "cfg - #{cfg}", "cfg.sub - #{sub}" ], files_shown

      @engine.parser.run "load #{sub}"
      @engine.parser.run "load #{cfg}"
      assert_equal [ "cfg - #{cfg}", "cfg.sub - #{sub}" ], files_shown
      assert_equal 2, @engine.heap.it.value
    end
  end

  #
  # The lines files shows.
  #
  def files_shown
    lines = []
    @engine.log.define_singleton_method( :show ) { |msg, *_rest| lines << msg }
    @engine.parser.run 'files'
    return lines
  ensure
    @engine.log.singleton_class.remove_method( :show )
  end

  def test_extra_words_warn_and_still_run

    warnings = capture_warnings { @engine.parser.run 'files all' }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "files takes no object; ignoring 'all'."
    refute @engine.error?
  end

  def test_bare_verb_does_not_warn
    warnings = capture_warnings { @engine.parser.run 'files' }
    assert_empty warnings
  end

  def test_files_with_nothing_open_sets_it_to_zero
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'files'
    assert_equal 0, @engine.heap.it.value
  end

end
