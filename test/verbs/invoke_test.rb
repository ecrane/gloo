require 'test_helper'

class InvokeTest < BaseEngineTest

  def test_the_keyword
    assert_equal 'invoke', Gloo::Verbs::Invoke.keyword
  end

  def test_the_keyword_shortcut
    assert_equal '~>', Gloo::Verbs::Invoke.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Invoke.doc_data
    assert_equal Gloo::Verbs::Invoke.keyword, data[:name]
    assert_equal Gloo::Verbs::Invoke.keyword_shortcut, data[:shortcut]
  end

  def test_invoking_function
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'invoke f'
    assert_equal 7, @engine.heap.it.value
  end

  def test_invoking_function_with_params
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'invoke add 3 4'
    assert_equal 7, @engine.heap.it.value
  end

  def test_invoking_with_shortcut
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run '~> f'
    assert_equal 7, @engine.heap.it.value
  end

  def test_missing_target_is_an_error
    @engine.parser.run 'invoke'
    assert @engine.error?
    assert_equal Gloo::Core::Invoker::NO_TARGET_ERR, @engine.heap.error.value
  end

  def test_unresolved_target_is_an_error
    @engine.parser.run 'invoke no.such.function'
    assert @engine.error?
    assert_equal Gloo::Core::NotFound.object( 'no.such.function' ), @engine.heap.error.value
  end

  def test_target_that_is_not_a_function_is_an_error
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'invoke not_a_function'
    assert @engine.error?
    assert_match Gloo::Core::Invoker::NOT_FUNCTION_ERR, @engine.heap.error.value
  end

  def test_params_left_out_keep_their_values
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'put 10 into add.params.y'
    [ 'invoke add 3', '~> add 3', 'show ~>( add 3 )', 'invoke add ( 1 + 2 )' ].each do |line|
      errors = capture_errors { @engine.parser.run line }
      assert_equal [], errors, line
      assert_equal 13, @engine.heap.it.value, line
    end

    @engine.parser.run 'invoke add'
    assert_equal 13, @engine.heap.it.value
  end

  def test_a_param_left_out_has_the_last_calls_value
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'invoke add 3 4'
    @engine.parser.run 'invoke add 1'
    assert_equal 5, @engine.heap.it.value
  end

  def test_too_many_params_is_an_error
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'invoke add 3 4 5'
    assert @engine.error?
    assert_match Gloo::Core::Invoker::PARAM_COUNT_ERR, @engine.heap.error.value
  end

  def test_invocation_failure_sets_it_to_false
    @engine.parser.run 'load ctrl/invoke'
    @engine.heap.it.set_to 'unchanged'
    @engine.parser.run 'invoke failing'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A failure before the function runs puts false in it
  # ---------------------------------------------------------------------

  def test_too_many_params_sets_it_false
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "show 'Hi'"
    @engine.parser.run 'invoke add 3 4 5'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_too_many_params_with_the_shortcut_sets_it_false
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "show 'Hi'"
    @engine.parser.run '~> add 3 4 5'
    assert_equal false, @engine.heap.it.value
  end

  def test_unresolved_target_sets_it_false
    @engine.parser.run "show 'Hi'"
    @engine.parser.run 'invoke no.such.function'
    assert_equal false, @engine.heap.it.value
  end

  def test_not_a_function_sets_it_false
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "show 'Hi'"
    @engine.parser.run 'invoke not_a_function'
    assert_equal false, @engine.heap.it.value
  end

  def test_missing_target_sets_it_false
    @engine.parser.run "show 'Hi'"
    @engine.parser.run 'invoke'
    assert_equal false, @engine.heap.it.value
  end

  def test_an_arg_naming_a_missing_object_is_an_error
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "show 'Hi'"
    @engine.parser.run 'invoke add no_such_obj 4'
    assert @engine.error?
    assert_equal Gloo::Core::NotFound.object( 'no_such_obj' ), @engine.heap.error.value
    assert_equal false, @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A computed object path: ( expr )
  # ---------------------------------------------------------------------

  def test_invoking_a_computed_function_with_params
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "create p as string : 'add'"
    @engine.parser.run 'invoke ( p ) 3 4'
    assert_equal 7, @engine.heap.it.value
  end

  def test_invoking_a_computed_function_without_params
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "create p as string : 'f'"
    @engine.parser.run 'invoke ( p )'
    assert_equal 7, @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A ( expr ) group as a parameter
  # ---------------------------------------------------------------------

  def test_a_group_is_one_param
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'create n as int : 4'
    {
      'invoke add ( n + 1 ) 3' => 8,
      'invoke add 3 ( n + 1 )' => 8,
      'invoke add (n + 1) ( 2 * ( 1 + 2 ) )' => 11,
      '~> add ( n ) ( 3 )' => 7,
      'invoke add ( ~>( add 1 2 ) * 2 ) ~>( add 1 1 )' => 8,
      'show ~>( add ( n - 1 ) ( n + 1 ) ) + 100' => 108
    }.each do |line, expected|
      @engine.parser.run line
      refute @engine.error?, line
      assert_equal expected, @engine.heap.it.value, line
    end
  end

  def test_a_computed_function_with_a_group_param
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run "create p as string : 'add'"
    @engine.parser.run 'invoke ( p ) ( 1 + 1 ) 3'
    assert_equal 5, @engine.heap.it.value
  end

  def test_groups_are_counted_as_one_param_each
    @engine.parser.run 'load ctrl/invoke'
    errors = capture_errors { @engine.parser.run 'invoke add ( 1 + 2 ) ( 3 + 4 ) 5' }
    assert_equal 1, errors.size
    assert_match( /takes 2, got 3/, errors.first )
  end

  def test_an_expression_without_parentheses_is_a_syntax_error
    @engine.parser.run 'load ctrl/invoke'
    [ 'invoke add 5 - 1', 'show ~>( add 5 - 1 )' ].each do |line|
      errors = capture_errors { @engine.parser.run line }
      assert_equal [ format( Gloo::Core::Invoker::OPERATOR_ERR, '-', '5 - 1' ) ], errors, line
      assert_equal false, @engine.heap.it.value unless line.start_with?( 'show' )
    end
  end

  def test_a_problem_in_a_group_stops_the_call
    @engine.parser.run 'load ctrl/invoke'
    errors = capture_errors { @engine.parser.run 'invoke add ( no_such_obj + 1 ) 4' }
    assert_equal [ Gloo::Core::NotFound.object( 'no_such_obj' ) ], errors
    assert_equal false, @engine.heap.it.value
  end

end
