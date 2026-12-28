require 'test_helper'

class VerbTest < BaseEngineTest

  def test_verb_creation
    o = Gloo::Core::Verb.new( @engine, nil )
    assert o
  end

  # ---------------------------------------------------------------------
  #    Verbs that take no object
  # ---------------------------------------------------------------------

  def test_extra_words_empty_for_a_bare_verb
    v = @engine.parser.parse_immediate 'cls'
    assert_equal '', v.extra_words
  end

  def test_extra_words_include_a_group
    v = @engine.parser.parse_immediate 'cls now ( 3 )'
    assert_equal 'now ( 3 )', v.extra_words
  end

  def test_extra_words_with_no_tokens
    v = Gloo::Verbs::Help.new( @engine, nil )
    assert_equal '', v.extra_words
  end

  # ---------------------------------------------------------------------
  #    A trailing ( expr ) as the last argument
  # ---------------------------------------------------------------------

  def test_take_evaluated_arg_without_params_changes_nothing
    v = @engine.parser.parse_immediate 'load lib yaml'
    assert v.take_evaluated_arg
    assert_equal 3, v.tokens.token_count
    assert_equal 'yaml', v.tokens.last
  end

  def test_take_evaluated_arg_adds_the_value_as_the_last_token
    v = @engine.parser.parse_immediate "load lib ( 'ya' 'ml' )"
    assert v.take_evaluated_arg
    assert_equal 3, v.tokens.token_count
    assert_equal 'yaml', v.tokens.last
  end

  def test_take_evaluated_arg_works_without_spaces_in_the_parens
    @engine.parser.run 'create n as string : yaml'
    v = @engine.parser.parse_immediate 'load lib (n)'
    assert v.take_evaluated_arg
    assert_equal 'yaml', v.tokens.last
  end

  def test_take_evaluated_arg_keeps_a_value_with_spaces_as_one_token
    v = @engine.parser.parse_immediate "load ( '/a b' '/c.gloo' )"
    assert v.take_evaluated_arg
    assert_equal 2, v.tokens.token_count
    assert_equal '/a b/c.gloo', v.tokens.last
  end

  def test_take_evaluated_arg_reports_an_expression_that_fails
    v = @engine.parser.parse_immediate 'load lib ( no_such_obj )'
    refute v.take_evaluated_arg
    assert @engine.error?
    assert_equal 5, v.tokens.token_count
  end

  # ---------------------------------------------------------------------
  #    A ( expr ) group at an object-path position
  # ---------------------------------------------------------------------

  #
  # Parse a command after creating p, a string holding the path t.s.
  #
  def parse_with_p( cmd )
    @engine.parser.run "create p as string : 't.s'"
    return @engine.parser.parse_immediate( cmd )
  end

  def test_take_path_arg_without_a_group_changes_nothing
    v = parse_with_p 'tell t.s to run'
    assert v.take_path_arg( 1 )
    assert_equal %w[tell t.s to run], v.tokens.tokens
  end

  def test_take_path_arg_works_out_a_group_mid_line
    v = parse_with_p 'tell ( p ) to run'
    assert v.take_path_arg( 1 )
    assert_equal %w[tell t.s to run], v.tokens.tokens
  end

  def test_take_path_arg_works_out_a_group_without_spaces
    v = parse_with_p 'tell (p) to run'
    assert v.take_path_arg( 1 )
    assert_equal %w[tell t.s to run], v.tokens.tokens
  end

  def test_take_path_arg_works_out_a_built_path
    v = parse_with_p "tell ('t.' 's') to run"
    assert v.take_path_arg( 1 )
    assert_equal %w[tell t.s to run], v.tokens.tokens
  end

  def test_take_path_arg_works_out_a_trailing_group
    v = parse_with_p "put 1 into ( 't.' 's' )"
    assert v.take_path_arg( 'into' )
    assert_equal %w[put 1 into t.s], v.tokens.tokens
  end

  def test_take_path_arg_works_out_a_trailing_group_as_the_only_argument
    v = parse_with_p 'list ( p )'
    assert v.take_path_arg( 1 )
    assert_equal %w[list t.s], v.tokens.tokens
  end

  def test_take_path_arg_leaves_message_params_alone
    v = parse_with_p 'tell ( p ) to run ( 1 )'
    assert v.take_path_arg( 1 )
    assert_equal %w[tell t.s to run ( 1 )], v.tokens.tokens
  end

  def test_take_path_arg_leaves_a_trailing_group_that_is_not_the_path
    v = parse_with_p 'tell t.s to run ( 1 )'
    assert v.take_path_arg( 1 )
    assert_equal %w[tell t.s to run ( 1 )], v.tokens.tokens
  end

  def test_take_path_arg_leaves_a_value_group_alone
    v = parse_with_p 'create x as string : ( p )'
    assert v.take_path_arg( 1 )
    assert_equal %w[create x as string : ( p )], v.tokens.tokens
  end

  def test_take_path_arg_at_two_positions
    @engine.parser.run "create q as string : 'x'"
    v = parse_with_p 'move ( p ) to ( q )'
    assert v.take_path_arg( 1 )
    assert v.take_path_arg( 'to' )
    assert_equal %w[move t.s to x], v.tokens.tokens
  end

  def test_take_path_arg_with_no_such_keyword_changes_nothing
    v = parse_with_p 'put 1 ( p )'
    assert v.take_path_arg( 'into' )
    assert_equal %w[put 1 ( p )], v.tokens.tokens
  end

  def test_take_path_arg_keeps_a_value_with_spaces_as_one_token
    v = parse_with_p "tell ( 'a b' '.c' ) to run"
    assert v.take_path_arg( 1 )
    assert_equal [ 'tell', 'a b.c', 'to', 'run' ], v.tokens.tokens
  end

  def test_take_path_arg_skips_a_paren_inside_quotes
    v = parse_with_p "tell ( 'x)' '.y' ) to run"
    assert v.take_path_arg( 1 )
    assert_equal [ 'tell', 'x).y', 'to', 'run' ], v.tokens.tokens
  end

  def test_take_path_arg_reports_an_expression_that_fails
    v = parse_with_p 'tell ( no_such_obj ) to run'
    refute v.take_path_arg( 1 )
    assert @engine.error?
    assert_equal %w[tell ( no_such_obj ) to run], v.tokens.tokens
  end

  def test_take_path_arg_reports_a_trailing_expression_that_fails
    v = parse_with_p 'list ( no_such_obj )'
    refute v.take_path_arg( 1 )
    assert @engine.error?
    assert_equal %w[list ( no_such_obj )], v.tokens.tokens
  end

  def test_take_path_arg_leaves_an_unclosed_group
    v = parse_with_p 'tell ( p to run'
    assert v.take_path_arg( 1 )
    assert_equal %w[tell ( p to run], v.tokens.tokens
  end

  def test_take_path_arg_reports_a_blank_path
    @engine.parser.run 'create b as string'
    v = @engine.parser.parse_immediate 'tell ( b ) to run'
    refute v.take_path_arg( 1 )
    assert_equal "Object path '( b )' is blank.", @engine.heap.error.value
  end

  def test_take_path_arg_reports_a_blank_trailing_path
    @engine.parser.run 'create b as string'
    v = @engine.parser.parse_immediate 'list ( b )'
    refute v.take_path_arg( 1 )
    assert_equal "Object path '( b )' is blank.", @engine.heap.error.value
  end

  def test_take_path_arg_with_no_tokens
    v = Gloo::Core::Verb.new( @engine, nil )
    assert v.take_path_arg( 1 )
  end

  # ---------------------------------------------------------------------
  #    Message params and a trailing keyword
  # ---------------------------------------------------------------------

  def test_message_params_are_the_words_after_the_message
    v = @engine.parser.parse_immediate "tell s to gsub 'a' 'b'"
    assert_equal [ "'a'", "'b'" ], v.message_params( 'to' ).tokens
  end

  def test_message_params_keep_a_group
    v = @engine.parser.parse_immediate "tell s to sub ( 'a' + 'b' ) 'x'"
    assert_equal [ '(', "'a'", '+', "'b'", ')', "'x'" ], v.message_params( 'to' ).tokens
  end

  def test_no_message_params_is_nil
    v = @engine.parser.parse_immediate 'tell s to run'
    assert_nil v.message_params( 'to' )
  end

  def test_split_at_last_word
    v = Gloo::Core::Verb.new( @engine, nil )
    before, after = v.split_at_last_word( %w['a' in green], 'in' )
    assert_equal %w['a'], before
    assert_equal %w[green], after
  end

  def test_split_at_last_word_uses_the_last_one
    v = Gloo::Core::Verb.new( @engine, nil )
    before, after = v.split_at_last_word( %w[x in y in red], 'in' )
    assert_equal %w[x in y], before
    assert_equal %w[red], after
  end

  def test_split_at_last_word_skips_a_word_inside_a_group
    v = Gloo::Core::Verb.new( @engine, nil )
    tokens = %w[x ( in )]
    assert_equal [ tokens, nil ], v.split_at_last_word( tokens, 'in' )
  end

  def test_split_at_last_word_skips_a_quoted_word
    v = Gloo::Core::Verb.new( @engine, nil )
    tokens = [ "'went in'" ]
    assert_equal [ tokens, nil ], v.split_at_last_word( tokens, 'in' )
  end

  def test_split_at_last_word_needs_something_on_both_sides
    v = Gloo::Core::Verb.new( @engine, nil )
    assert_equal [ %w[x in], nil ], v.split_at_last_word( %w[x in], 'in' )
    assert_equal [ %w[in red], nil ], v.split_at_last_word( %w[in red], 'in' )
  end

  def test_take_evaluated_arg_works_out_a_group_after_a_word
    @engine.parser.run 'create n as string : str'
    v = @engine.parser.parse_immediate "exists? object ( n 'ing' )"
    assert v.take_evaluated_arg
    assert_equal %w[exists? object string], v.tokens.tokens
  end

end
