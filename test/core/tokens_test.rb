require 'test_helper'

class TokensTest < BaseTest

  def test_tokenize_with_quotes_trailing_space
    o = Gloo::Core::Tokens.new( '"space "' )
    assert o
    assert_equal 1, o.token_count
    assert_equal '"space "', o.first
    assert_equal '"space "', o.last
  end

  def test_tokenize_with_quotes_leading_space
    o = Gloo::Core::Tokens.new( '" space"' )
    assert o
    assert_equal 1, o.token_count
    assert_equal '" space"', o.first
    assert_equal '" space"', o.last
  end

  def test_creation_of_token_list
    o = Gloo::Core::Tokens.new( 'quit' )
    assert o
  end

  def test_creation_of_token_list_with_string
    str = 'create thing : "a string with spaces"'
    o = Gloo::Core::Tokens.new( str )
    assert o
    assert_equal 4, o.token_count
  end

  def test_tokenize
    str = 'create thing as string : "a string with spaces"'
    o = Gloo::Core::Tokens.new( str )
    assert o
    assert_equal 6, o.token_count
    assert_equal 'create', o.first
    assert_equal 'thing', o.second
    assert_equal 'as', o.at( 2 )
    assert_equal 'string', o.at( 3 )
    assert_equal ':', o.at( 4 )
    assert_equal '"a string with spaces"', o.last
  end

  def test_tokenize_with_quotes
    str = '"a string with spaces"'
    o = Gloo::Core::Tokens.new( str )
    assert o
    assert_equal 1, o.token_count
    assert_equal '"a string with spaces"', o.first
    assert_equal '"a string with spaces"', o.last
  end

  def test_tokenize_single_quoted_literal_containing_double_quotes
    o = Gloo::Core::Tokens.new( %q{put '{"x":1}' into t.s} )
    assert_equal 4, o.token_count
    assert_equal 'put', o.first
    assert_equal %q('{"x":1}'), o.at( 1 )
    assert_equal 'into', o.at( 2 )
    assert_equal 't.s', o.at( 3 )
  end

  def test_tokenize_double_quoted_literal_containing_single_quote
    o = Gloo::Core::Tokens.new( %q{put "it's here" into s} )
    assert_equal 4, o.token_count
    assert_equal %q("it's here"), o.at( 1 )
  end

  def test_tokenize_keeps_an_escaped_quote_inside_the_string
    o = Gloo::Core::Tokens.new( 'show "say \\"hi\\""' )
    assert_equal 2, o.token_count
    assert_equal '"say \\"hi\\""', o.last
  end

  def test_tokenize_two_separate_quoted_strings
    o = Gloo::Core::Tokens.new( "show 'a' + 'b'" )
    assert_equal 4, o.token_count
    assert_equal "'a'", o.at( 1 )
    assert_equal '+', o.at( 2 )
    assert_equal "'b'", o.at( 3 )
  end

  def test_token_count
    o = Gloo::Core::Tokens.new( 'quit' )
    assert_equal 1, o.token_count
    o = Gloo::Core::Tokens.new( '' )
    assert_equal 0, o.token_count
    o = Gloo::Core::Tokens.new( 'create thing' )
    assert_equal 2, o.token_count
  end

  def test_that_list_contains_item
    o = Gloo::Core::Tokens.new( 'quit' )
    assert o.tokens
    assert_equal 1, o.tokens.count
  end

  def test_the_verb
    o = Gloo::Core::Tokens.new( 'quit' )
    assert o
    assert_equal 1, o.token_count
    assert o.verb
    assert_equal 'quit', o.verb
  end

  def test_empty_params
    o = Gloo::Core::Tokens.new( 'quit' )
    assert o
    assert_equal [], o.params
  end

  def test_one_param
    o = Gloo::Core::Tokens.new( 'show me' )
    assert o
    assert_equal 1, o.params.count
    assert_equal 'me', o.params.first
  end

  def test_two_param
    o = Gloo::Core::Tokens.new( 'show me more' )
    assert o
    assert_equal 2, o.params.count
    assert_equal 'me', o.params.first
    assert_equal 'more', o.params.last
  end

  def test_first_token
    o = Gloo::Core::Tokens.new( 'create thing' )
    assert_equal 'create', o.first
  end

  def test_last_token
    o = Gloo::Core::Tokens.new( 'create thing' )
    assert_equal 'thing', o.last
    o = Gloo::Core::Tokens.new( 'one' )
    assert_equal 'one', o.last
    o = Gloo::Core::Tokens.new( 'one two three 4 5' )
    assert_equal '5', o.last
  end

  def test_second_token
    o = Gloo::Core::Tokens.new( 'create thing' )
    assert_equal 'thing', o.second
  end

  def test_token_at_wrong_index
    o = Gloo::Core::Tokens.new( 'create thing' )
    refute o.at( 13 )
  end

  def test_token_at
    o = Gloo::Core::Tokens.new( 'create thing' )
    assert_equal 'create', o.at( 0 )
    assert_equal 'thing', o.at( 1 )

    o = Gloo::Core::Tokens.new( 'one two three 4 5' )
    assert_equal 'one', o.at( 0 )
    assert_equal '4', o.at( 3 )
    assert_equal '5', o.at( 4 )
  end

  def test_empty_token_list
    o = Gloo::Core::Tokens.new( '' )
    refute o.verb
    refute o.first
    refute o.second
  end

  def test_index_of
    o = Gloo::Core::Tokens.new( 'create thing' )
    assert_equal 0, o.index_of( 'create' )
    assert_equal 0, o.index_of( 'Create' )
    assert_equal 0, o.index_of( 'CREATE' )
    assert_equal 1, o.index_of( 'thing' )
    assert_equal 1, o.index_of( 'THING' )
    refute o.index_of( 'xyz' )
  end

  #
  # index_of (and everything built on it: before_token, after_token,
  # tokens_after, expr_after) also accepts an array of candidate
  # keywords, matching whichever one occurs earliest -- not just
  # whichever happens to be present. This is what lets if/unless treat
  # 'then'/'do' as interchangeable while still keying the split on the
  # separator actually used first.
  #
  def test_index_of_with_multiple_candidates_finds_the_earliest
    o = Gloo::Core::Tokens.new( 'if x then unless y do z' )
    assert_equal 2, o.index_of( %w[then do] )
    assert_equal 2, o.index_of( %w[do then] )
    assert_equal 5, o.index_of( 'do' )

    refute o.index_of( %w[xyz abc] )
  end

  def test_after_token
    o = Gloo::Core::Tokens.new( 'create thing as string' )
    assert_equal 'string', o.after_token( 'as' )
    assert_equal 'string', o.after_token( 'AS' )
    o = Gloo::Core::Tokens.new( 'AS string' )
    assert_equal 'string', o.after_token( 'as' )
    assert_equal 'string', o.after_token( 'AS' )
  end

  def test_tokens_with_decimal
    o = Gloo::Core::Tokens.new( '= 2.3 + 3.4' )
    assert_equal 4, o.token_count
  end

  def test_before_token
    o = Gloo::Core::Tokens.new( 'put 2 + 3 into x' )
    assert_equal 6, o.token_count
    before = o.before_token 'into'
    assert_equal 4, before.count
  end

  def test_tokens_after
    o = Gloo::Core::Tokens.new( 'if true then show 2 + 5' )
    arr = o.tokens_after( 'then' )
    assert arr
    assert_equal 4, arr.count
    assert_equal 'show', arr.first
  end

  def test_expr_after
    o = Gloo::Core::Tokens.new( 'if true then show 2 + 5' )
    str = o.expr_after( 'then' )
    assert str
    assert_equal 'show 2 + 5', str
  end

  def test_expr_after_builds_a_string_without_warnings
    o = Gloo::Core::Tokens.new( 'if true then show 2 + 5' )
    assert_no_deprecation_warnings { o.expr_after( 'then' ) }
  end

  def test_before_token_and_expr_after_with_multiple_candidates
    o = Gloo::Core::Tokens.new( 'if x then unless y do z' )
    assert_equal %w[if x], o.before_token( %w[then do] )
    assert_equal 'unless y do z', o.expr_after( %w[then do] )
  end

  def test_tokenize_with_inline_invoke_call
    o = Gloo::Core::Tokens.new( 'show invoke( functions.add 3 4 )' )
    assert_equal 2, o.token_count
    assert_equal 'show', o.first
    assert_equal 'invoke( functions.add 3 4 )', o.second
  end

  def test_tokenize_with_inline_shortcut_call
    o = Gloo::Core::Tokens.new( 'show ~>( functions.add 3 4 )' )
    assert_equal 2, o.token_count
    assert_equal '~>( functions.add 3 4 )', o.second
  end

  def test_tokenize_with_inline_call_mid_expression
    o = Gloo::Core::Tokens.new( 'put invoke( functions.add 3 4 ) into x' )
    assert_equal 4, o.token_count
    assert_equal 'put', o.first
    assert_equal 'invoke( functions.add 3 4 )', o.at( 1 )
    assert_equal 'into', o.at( 2 )
    assert_equal 'x', o.at( 3 )
  end

  def test_tokenize_with_inline_call_containing_quoted_arg
    o = Gloo::Core::Tokens.new( 'show invoke( functions.greet "Bob Smith" )' )
    assert_equal 2, o.token_count
    assert_equal 'invoke( functions.greet "Bob Smith" )', o.second
  end

  def test_tokenize_does_not_treat_a_word_ending_in_invoke_as_a_call
    o = Gloo::Core::Tokens.new( 'show reinvoke( x )' )
    assert_equal 4, o.token_count
    assert_equal 'reinvoke(', o.at( 1 )
  end

  def test_tokenize_with_unclosed_call_falls_back_to_plain_tokens
    o = Gloo::Core::Tokens.new( 'show invoke( functions.add 3 4' )
    assert_equal 5, o.token_count
    assert_equal 'invoke(', o.at( 1 )
  end

  def test_a_malformed_nearest_reference_is_a_syntax_problem
    err = Gloo::Core::Here::BAD_NEAREST_ERR
    assert_equal format( err, '^[can' ), Gloo::Core::Tokens.new( 'show ^[can.x' ).syntax_problem
    assert_equal format( err, '^[]' ), Gloo::Core::Tokens.new( 'put 1 into ^[].x' ).syntax_problem
    assert_nil Gloo::Core::Tokens.new( 'show ^[can].x' ).syntax_problem
    # Quoted text isn't a path.
    assert_nil Gloo::Core::Tokens.new( "show '^[can'" ).syntax_problem
  end

  def test_syntax_problem
    assert_nil Gloo::Core::Tokens.new( 'show "hello"' ).syntax_problem
    assert_nil Gloo::Core::Tokens.new( 'show "a (b"' ).syntax_problem
    assert_nil Gloo::Core::Tokens.new( 'show "it\\"s"' ).syntax_problem
    assert_nil Gloo::Core::Tokens.new( 'show invoke( f 1 )' ).syntax_problem
    assert_equal Gloo::Core::Tokens::UNCLOSED_QUOTE_ERR,
      Gloo::Core::Tokens.new( 'show "hello' ).syntax_problem
    assert_equal Gloo::Core::Tokens::UNCLOSED_PAREN_ERR,
      Gloo::Core::Tokens.new( 'show (1 +' ).syntax_problem
    assert_equal Gloo::Core::Tokens::UNMATCHED_PAREN_ERR,
      Gloo::Core::Tokens.new( 'show 1 )' ).syntax_problem
  end

  def test_with_token_adds_a_token_at_the_end
    t = Gloo::Core::Tokens.new( 'load lib' )
    t2 = t.with_token( 'md' )
    assert_equal 3, t2.token_count
    assert_equal 'md', t2.last
  end

  def test_with_token_keeps_a_token_with_spaces_whole
    t = Gloo::Core::Tokens.new( 'load' ).with_token( '/a b/c.gloo' )
    assert_equal 2, t.token_count
    assert_equal '/a b/c.gloo', t.second
  end

  def test_with_token_leaves_the_original_alone
    t = Gloo::Core::Tokens.new( 'load lib' )
    t.with_token( 'md' )
    assert_equal 2, t.token_count
  end

  def test_with_tokens_replaced_puts_one_token_in_place_of_a_range
    t = Gloo::Core::Tokens.new( 'tell ( p ) to run' )
    t2 = t.with_tokens_replaced( 1, 3, 'a b.c' )
    assert_equal [ 'tell', 'a b.c', 'to', 'run' ], t2.tokens
  end

  def test_with_tokens_replaced_leaves_the_original_alone
    t = Gloo::Core::Tokens.new( 'tell ( p ) to run' )
    t.with_tokens_replaced( 1, 3, 'x' )
    assert_equal %w[tell ( p ) to run], t.tokens
  end

  def test_text_after_is_the_rest_as_written
    t = Gloo::Core::Tokens.new( "create s as string : 'a'  and  b" )
    assert_equal "'a'  and  b", t.text_after( ':' )
  end

  def test_text_after_a_missing_token_is_nil
    assert_nil Gloo::Core::Tokens.new( 'create s as string' ).text_after( ':' )
  end

  def test_text_after_the_last_token_is_nil
    assert_nil Gloo::Core::Tokens.new( 'create s as string :  ' ).text_after( ':' )
  end

  def test_text_after_reads_the_command_as_written_after_a_replacement
    t = Gloo::Core::Tokens.new( "create ( 'a' ) as string : two words" )
    t2 = t.with_tokens_replaced( 1, 3, 'a' )
    assert_equal 'two words', t2.text_after( ':' )
  end

  def test_text_after_skips_a_match_inside_an_earlier_token
    t = Gloo::Core::Tokens.new( "create ( 'x:' ) as string : value" )
    assert_equal 'value', t.text_after( ':' )
  end

end
