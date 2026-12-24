require 'test_helper'

class FunctionTest < BaseEngineTest

  def test_the_typename
    assert_equal 'function', Gloo::Objs::Function.typename
  end

  def test_the_short_typename
    assert_equal 'ƒ', Gloo::Objs::Function.short_typename
  end

  def test_doc_data
    data = Gloo::Objs::Function.doc_data
    assert_equal Gloo::Objs::Function.typename, data[:name]
    assert_equal Gloo::Objs::Function.short_typename, data[:shortcut]
  end

  def test_find_type
    assert @dic.find_obj( 'function' )
    assert @dic.find_obj( 'FUNCTION' )
    assert @dic.find_obj( 'ƒ' )
  end

  def test_messages
    msgs = Gloo::Objs::Function.messages
    assert msgs
    assert msgs.include?( 'invoke' )
  end

  def test_adds_children_on_create
    o = Gloo::Objs::Function.new @engine
    assert o.add_children_on_create?
  end

  def test_creating_function_object
    o = @engine.parser.parse_immediate "create f as ƒ"
    o.run

    func = @engine.heap.root.children.first
    assert func
    assert func.children.count.positive?

    params = func.children.first
    assert params
    assert_equal 'params', params.name
  end

  def test_params_hash
    o = @engine.parser.parse_immediate "create f as ƒ"
    o.run
    func = @engine.heap.root.children.first

    h = func.params_hash
    assert h
    assert h.is_a?( Hash )
  end

  def test_result
    o = @engine.parser.parse_immediate "create f as ƒ"
    o.run
    func = @engine.heap.root.children.first

    result = func.result
    assert_equal '', result
  end

  def test_invoke_sets_it_on_success
    @engine.parser.run 'load ctrl/invoke'
    func = @engine.heap.root.find_child 'f'

    result = func.invoke( [] )
    assert_equal 7, result
    assert_equal 7, @engine.heap.it.value
    refute @engine.error?
  end

  def test_invoke_sets_it_to_false_on_failure
    @engine.parser.run 'load ctrl/invoke'
    @engine.heap.it.set_to 'unchanged'
    func = @engine.heap.root.find_child 'failing'

    result = func.invoke( [] )
    assert_nil result
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  #
  # A function with an after_invoke that changes it, and its result.
  #
  def make_function_with_after( on_invoke )
    @engine.parser.run 'create n as int : 0'
    @engine.parser.run 'create seen as string'
    @engine.parser.run 'create f as function'
    f = @engine.heap.root.find_child( 'f' )
    f.find_child( 'on_invoke' ).set_value on_invoke
    f.find_child( 'result' ).set_value 'before'
    after = @engine.factory.create_script 'after_invoke', '', f
    after.set_array_value [ 'put it into seen', "put 'cleared' into ^.result", 'tell n to inc' ]
    return f
  end

  def test_after_invoke_does_not_change_it
    make_function_with_after "put 'answer' into ^.result"
    [ 'invoke f', '~> f', 'tell f to invoke' ].each_with_index do |line, i|
      @engine.parser.run line
      assert_equal 'answer', @engine.heap.it.value, line
      assert_equal i + 1, @engine.heap.root.find_child( 'n' ).value, line
    end
    assert_equal 'answer', @engine.heap.root.find_child( 'seen' ).value
  end

  def test_after_invoke_does_not_change_it_after_a_failure
    make_function_with_after 'put no_such_object into ^.result'
    capture_errors { @engine.parser.run 'invoke f' }
    assert_equal false, @engine.heap.it.value
    assert_equal 1, @engine.heap.root.find_child( 'n' ).value
  end

  def test_an_error_in_after_invoke_leaves_the_result_in_it
    f = make_function_with_after "put 'answer' into ^.result"
    f.find_child( 'after_invoke' ).set_array_value [ 'put no_such_object into ^.result' ]
    errors = capture_errors { @engine.parser.run 'invoke f' }
    assert_equal 1, errors.size
    assert_equal 'answer', @engine.heap.it.value
  end

end
