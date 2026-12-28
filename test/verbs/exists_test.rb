require 'test_helper'

class ExistsTest < BaseEngineTest

  def test_the_keyword
    o = Gloo::Verbs::Exists.keyword
    assert_equal 'exists?', o
  end

  def test_the_keyword_shortcut
    assert_equal 'exist', Gloo::Verbs::Exists.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Exists.doc_data
    assert_equal Gloo::Verbs::Exists.keyword, data[:name]
    assert_equal Gloo::Verbs::Exists.keyword_shortcut, data[:shortcut]
  end

  def test_exists_object
    @engine.parser.run 'exists? object string'
    assert @engine.heap.it.value

    @engine.parser.run 'exists? any string'
    assert @engine.heap.it.value

    @engine.parser.run 'exists? any asfasf'
    refute @engine.heap.it.value

    @engine.parser.run 'exists? string asfasf'
    refute @engine.heap.it.value

    @engine.parser.run 'exists? string'
    assert @engine.heap.it.value

    @engine.parser.run 'exists? can'
    assert @engine.heap.it.value

    @engine.parser.run 'exist can'
    assert @engine.heap.it.value

    @engine.parser.run 'exist asdfasdf'
    refute @engine.heap.it.value
  end

  def test_exists_verb
    @engine.parser.run 'exists? verb show'
    assert @engine.heap.it.value

    @engine.parser.run 'exists? verb asfasf'
    refute @engine.heap.it.value

    @engine.parser.run 'exists? 23af23'
    refute @engine.heap.it.value

    @engine.parser.run 'exist verb tell'
    assert @engine.heap.it.value

    @engine.parser.run 'exist verb show'
    assert @engine.heap.it.value

    @engine.parser.run 'exists? if'
    assert @engine.heap.it.value

    @engine.parser.run 'exists? unless'
    assert @engine.heap.it.value

    @engine.parser.run 'exist @'
    assert @engine.heap.it.value

    @engine.parser.run 'exist .'
    assert @engine.heap.it.value
  end

  def test_exists_with_too_many_args_sets_it_false
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'exists? a b c'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_exists_with_no_kind_finds_an_instance
    @engine.parser.run 'create q as can'
    @engine.parser.run "create q.x as string : 'hi'"
    @engine.parser.run 'exists? q.x'
    assert_equal true, @engine.heap.it.value
    @engine.parser.run 'exists? any q.x'
    assert_equal true, @engine.heap.it.value
    @engine.parser.run 'exists? q.nope'
    assert_equal false, @engine.heap.it.value
    refute @engine.error?
  end

  def test_exists_object_does_not_find_an_instance
    @engine.parser.run 'create q as can'
    @engine.parser.run 'exists? object q'
    assert_equal false, @engine.heap.it.value
  end

  def test_exists_with_an_unknown_kind_is_a_syntax_error
    @engine.parser.run 'create q as can'
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'exists? instanse q'
    assert @engine.error?
    assert_includes @engine.heap.error.value, "Unknown kind 'instanse'! Use any, object, verb or instance."
    assert_equal false, @engine.heap.it.value
  end

  def test_library_check_still_changes_on_load
    keeping_the_dictionary_as_it_was do
      # Other tests may have left its types registered: start without them.
      @engine.parser.run 'load lib yaml'
      @engine.parser.run 'unload lib yaml'
      @engine.parser.run 'exists? yaml'
      assert_equal false, @engine.heap.it.value

      @engine.parser.run 'load lib yaml'
      @engine.parser.run 'exists? yaml'
      assert_equal true, @engine.heap.it.value
      @engine.parser.run 'exists? object yaml'
      assert_equal true, @engine.heap.it.value
    end
  end

  def test_exists_with_a_computed_name
    @engine.parser.run 'create n as string : string'
    @engine.parser.run 'exists? ( n )'
    refute @engine.error?
    assert_equal true, @engine.heap.it.value
  end

  def test_exists_object_with_a_computed_name
    @engine.parser.run 'create n as string : str'
    @engine.parser.run "exists? object ( n 'ing' )"
    assert_equal true, @engine.heap.it.value

    @engine.parser.run "exists? object ( n 'ange' )"
    assert_equal false, @engine.heap.it.value
    refute @engine.error?
  end

  def test_exists_verb_with_a_computed_name
    @engine.parser.run 'create v as string : show'
    @engine.parser.run 'exists? verb ( v )'
    refute @engine.error?
    assert_equal true, @engine.heap.it.value
  end

  def test_exists_instance_with_a_computed_path
    @engine.parser.run 'create q as can'
    @engine.parser.run "create q.x as string : 'hi'"
    @engine.parser.run "create p as string : 'q.x'"
    @engine.parser.run 'exists? instance ( p )'
    refute @engine.error?
    assert_equal true, @engine.heap.it.value
  end

  def test_exists_with_a_computed_name_from_an_unknown_object_is_an_error
    @engine.parser.run 'exists? ( no_such_obj )'
    assert @engine.error?
    refute_equal Gloo::Verbs::Exists::WRONG_NUM_ARGS_ERR, @engine.heap.error.value
    assert_equal false, @engine.heap.it.value
  end

  def test_a_group_right_after_the_verb_is_its_argument
    @engine.parser.run 'create n as int : 2'
    @engine.parser.run 'create list as can'
    @engine.parser.run 'create list.2 as int'
    @engine.parser.run "exists? ( 'list.' n )"
    assert_equal true, @engine.heap.it.value
  end

end
