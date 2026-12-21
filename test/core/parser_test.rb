require 'test_helper'

class ParserTest < BaseEngineTest

  def test_parser_constrution
    o = Gloo::Core::Parser.new @engine
    assert o
  end

  def test_parse_immediate
    assert @engine.running
    i = @engine.parser.parse_immediate 'quit'
    assert i
  end

  def test_parse_immediate_no_verb
    assert @engine.running
    i = @engine.parser.parse_immediate 'xxxxxyyyyyzzzz'
    refute i
  end

  def test_parser_run
    @engine.parser.run 'show 10 + 3 - 0'
    assert_equal 13, @engine.heap.it.value
  end

  # -------------------------------------------------------------------
  #   Inline trailing comments
  # -------------------------------------------------------------------

  def test_strip_comment_removes_a_trailing_comment
    p = @engine.parser
    assert_equal 'show it', p.strip_comment( 'show it # trailing comment' )
    assert_equal 'show 3 + 4', p.strip_comment( 'show 3 + 4 # math' )
  end

  def test_strip_comment_leaves_a_plain_command_alone
    p = @engine.parser
    assert_equal 'show it', p.strip_comment( 'show it' )
  end

  def test_strip_comment_keeps_a_hash_inside_quotes
    p = @engine.parser
    assert_equal "show 'a # b'", p.strip_comment( "show 'a # b'" )
    assert_equal 'show "a # b"', p.strip_comment( 'show "a # b"' )
  end

  def test_strip_comment_keeps_a_hash_glued_to_text
    p = @engine.parser
    assert_equal 'create u as uri : http://x?id=1#frag',
                 p.strip_comment( 'create u as uri : http://x?id=1#frag' )
  end

  def test_strip_comment_after_a_quoted_string
    p = @engine.parser
    assert_equal "show 'literal'", p.strip_comment( "show 'literal' # note" )
  end

  def test_strip_comment_on_a_whole_line_comment
    assert_equal '', @engine.parser.strip_comment( '# just a comment' )
  end

  def test_parse_immediate_ignores_a_trailing_comment
    i = @engine.parser.parse_immediate 'show 3 + 4 # this is math'
    i.run
    assert_equal 7, @engine.heap.it.value
  end

  def test_parse_immediate_returns_nil_for_a_comment_only_line
    refute @engine.parser.parse_immediate '# nothing to run here'
    refute @engine.error?
  end

  def test_show_it_with_a_trailing_comment_when_it_is_a_boolean
    @engine.parser.run 'create s as string : hello'
    @engine.parser.run 'check s for blank?'
    @engine.parser.run 'show it # should print false, not blank'
    assert_equal false, @engine.heap.it.value
  end

  # Parentheses only group: the parser keeps a trailing group in the
  # command, whatever comes before it.
  def test_a_trailing_group_stays_in_the_command
    [ 'show x (p)', 'show ( 1 + 2 ) ( 3 )', "put 1 into ( 'list.' n )",
      'tell t to run ( 1 )', 'show invoke( functions.add 3 4 )' ].each do |c|
      v = @engine.parser.parse_immediate c
      assert_equal Gloo::Core::Tokens.new( c ).tokens, v.tokens.tokens, c
    end
  end

  def test_a_trailing_group_is_part_of_the_value
    @engine.parser.run "eval 'a' ( 2 + 3 )"
    assert_equal 'a5', @engine.heap.it.value
  end

  def test_a_group_after_a_label_is_part_of_what_is_shown
    @engine.parser.run "show 'total: ' ( 2 + 3 )"
    assert_equal 'total: 5', @engine.heap.it.value
  end

end
