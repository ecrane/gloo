require 'test_helper'

class RedirectTest < BaseEngineTest

  def test_the_keyword
    assert_equal 'redirect', Gloo::Verbs::Redirect.keyword
  end

  def test_the_keyword_shortcut
    assert_equal 'go', Gloo::Verbs::Redirect.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Redirect.doc_data
    assert_equal Gloo::Verbs::Redirect.keyword, data[:name]
    assert_equal Gloo::Verbs::Redirect.keyword_shortcut, data[:shortcut]
  end

  def test_running_script
    s = 'load ctrl/redirect'
    @engine.parser.run s
    assert_equal 1, @engine.heap.root.child_count
    @engine.parser.run 'run redirect.s'
    assert_equal 3, @engine.heap.it.value
  end

  def test_redirect_to_missing_target_is_an_error
    @engine.parser.run 'redirect no.such.script'
    assert @engine.error?
    assert_equal Gloo::Core::NotFound.object( 'no.such.script' ),
      @engine.heap.error.value
  end

  def test_redirect_to_it_is_an_error
    @engine.parser.run 'create c as can'
    @engine.parser.run "create c.x as string : 'ex'"
    @engine.parser.run "eval 'abc'"
    @engine.parser.run "redirect it"
    assert @engine.error?
    assert_includes @engine.heap.error.value, "it isn't an object and can't be redirected to;"
    assert_equal 'abc', @engine.heap.it.value
  end

  def test_a_hard_redirect_ends_with_hard
    v = @engine.parser.parse_immediate "redirect 'https://example.com/' hard"
    assert v.send( :is_hard_redirect? )
  end

  def test_a_redirect_without_hard_is_not_hard
    v = @engine.parser.parse_immediate 'redirect some.page'
    refute v.send( :is_hard_redirect? )
  end

  def test_a_hard_redirect_outside_a_web_app_is_an_error
    @engine.parser.run "redirect 'https://example.com/' hard"
    assert_equal Gloo::Verbs::Redirect::APP_NOT_RUNING_ERR, @engine.heap.error.value
  end

end
