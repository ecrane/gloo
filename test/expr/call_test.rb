require 'test_helper'

class CallTest < BaseEngineTest

  def test_call_recognizes_invoke_form
    assert Gloo::Expr::Call.call?( 'invoke( add 3 4 )' )
  end

  def test_call_recognizes_shortcut_form
    assert Gloo::Expr::Call.call?( '~>( add 3 4 )' )
  end

  def test_call_rejects_plain_reference
    refute Gloo::Expr::Call.call?( 'functions.add' )
  end

  def test_call_rejects_non_string
    refute Gloo::Expr::Call.call?( nil )
    refute Gloo::Expr::Call.call?( 42 )
  end

  def test_parses_target_and_args
    call = Gloo::Expr::Call.new( @engine, 'invoke( add 3 4 )' )
    assert_equal 'add', call.target
    assert_equal [ '3', '4' ], call.arg_tokens
  end

  def test_parses_target_with_no_args
    call = Gloo::Expr::Call.new( @engine, 'invoke( f )' )
    assert_equal 'f', call.target
    assert_equal [], call.arg_tokens
  end

  def test_parses_quoted_arg_as_one_token
    call = Gloo::Expr::Call.new( @engine, 'invoke( greet "Bob Smith" )' )
    assert_equal 'greet', call.target
    assert_equal [ '"Bob Smith"' ], call.arg_tokens
  end

  def test_value_invokes_the_function
    @engine.parser.run 'load ctrl/invoke'
    call = Gloo::Expr::Call.new( @engine, 'invoke( add 3 4 )' )
    assert_equal 7, call.value
  end

  def test_value_returns_nil_and_reports_error_on_failure
    @engine.parser.run 'load ctrl/invoke'
    call = Gloo::Expr::Call.new( @engine, 'invoke( no.such.function )' )
    assert_nil call.value
    assert @engine.error?
  end

  def test_a_failed_inline_call_in_put_sets_it_false
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'create x as string : unchanged'
    @engine.parser.run 'put invoke( add 3 4 5 ) into x'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
    assert_equal 'unchanged', @engine.heap.root.find_child( 'x' ).value
  end

  def test_a_failed_inline_shortcut_call_in_put_sets_it_false
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'create x as string : unchanged'
    @engine.parser.run 'put ~>( add 3 4 5 ) into x'
    assert_equal false, @engine.heap.it.value
  end

  def test_value_sets_it_false_on_failure
    @engine.parser.run 'load ctrl/invoke'
    @engine.heap.it.set_to 'before'
    Gloo::Expr::Call.new( @engine, 'invoke( add 3 4 5 )' ).value
    assert_equal false, @engine.heap.it.value
  end

  def test_an_inline_arg_naming_a_missing_object_is_an_error
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'create x as int : 5'
    @engine.parser.run 'put invoke( add no_such_obj 4 ) into x'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
    assert_equal 5, @engine.heap.root.find_child( 'x' ).value
  end

  def test_a_group_can_be_the_target
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "create p as string : 'add'"
    assert_equal 7, Gloo::Expr::Call.new( @engine, '~>( ( p ) 3 4 )' ).value
  end

  def test_a_blank_target_group_is_reported
    @engine.parser.run "create p as string : ''"
    errors = capture_errors { assert_nil Gloo::Expr::Call.new( @engine, '~>( ( p ) 3 4 )' ).value }
    assert_equal [ format( Gloo::Core::Verb::BLANK_PATH_ERR, 'p' ) ], errors
  end

end
