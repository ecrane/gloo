require 'test_helper'

class CheckTest < BaseEngineTest

  def test_the_keyword
    assert_equal 'check', Gloo::Verbs::Check.keyword
  end

  def test_the_keyword_shortcut
    assert_equal '<-', Gloo::Verbs::Check.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Check.doc_data
    assert_equal Gloo::Verbs::Check.keyword, data[:name]
    assert_equal Gloo::Verbs::Check.keyword_shortcut, data[:shortcut]
  end

  def test_sending_message_with_check
    o = @engine.parser.parse_immediate 'create s as string'
    o.run
    assert_equal 1, @engine.heap.root.child_count
    o = @engine.parser.parse_immediate 'check s for blank?'
    o.run
    assert @engine.heap.it.value
  end

  def test_object_not_found
    @engine.parser.run 'check x.y.z for blank?'
    assert @engine.error?
    assert_equal Gloo::Core::NotFound.object( 'x.y.z' ), @engine.heap.error.value
  end

  def test_unknown_msg
    @engine.parser.run 'check x.y.z for '
    assert @engine.error?
    assert_equal Gloo::Verbs::Check::UNKNOWN_MSG_ERR, @engine.heap.error.value
  end

  def test_missing_to
    @engine.parser.run 'check x.y.z '
    assert @engine.error?
    assert_equal Gloo::Verbs::Check::UNKNOWN_MSG_ERR, @engine.heap.error.value
  end

  def test_empty_tell
    @engine.parser.run 'check '
    assert @engine.error?
    assert_equal Gloo::Verbs::Check::UNKNOWN_MSG_ERR, @engine.heap.error.value
  end

  def test_check_it_is_an_error
    @engine.parser.run 'create c as can'
    @engine.parser.run "create c.x as string : 'ex'"
    @engine.parser.run "eval 'abc'"
    @engine.parser.run "check it for starts_with? 'a'"
    assert @engine.error?
    assert_includes @engine.heap.error.value, "it isn't an object and can't be sent messages;"
    assert_equal 'abc', @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A computed object path: ( expr )
  # ---------------------------------------------------------------------

  def test_check_a_computed_object
    @engine.parser.run 'create s as string'
    @engine.parser.run "create p as string : 's'"
    @engine.parser.run 'check ( p ) for blank?'
    refute @engine.error?
    assert_equal true, @engine.heap.it.value
  end


  def test_check_with_a_param_without_parens
    @engine.parser.run 'create s as string : Eric'
    @engine.parser.run "check s for starts_with? 'E'"
    refute @engine.error?
    assert_equal true, @engine.heap.it.value
  end

  def test_check_with_a_param_in_a_group
    @engine.parser.run 'create s as string : Eric'
    @engine.parser.run "check s for starts_with? ( 'E' )"
    refute @engine.error?
    assert_equal true, @engine.heap.it.value
  end

end
