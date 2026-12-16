require 'test_helper'

class ItemSplitterTest < Minitest::Test

  def test_a_bare_line_is_an_untyped_item
    assert_split [ 'untyped', 'red', :bare ], "    red\n"
    assert_split [ 'untyped', 'light blue', :bare ], "    light blue  \n"
  end

  def test_brackets_holding_more_than_a_word_are_part_of_the_value
    assert_split [ 'untyped', '[[🚹 Mark G. Graff]]', :bare ], '  [[🚹 Mark G. Graff]]'
    assert_split [ 'untyped', '[ ] buy milk', :bare ], '  [ ] buy milk'
    assert_split [ 'untyped', '[a b] c', :bare ], '  [a b] c'
  end

  def test_a_single_word_bracket_is_a_type
    assert_split [ 'int', '3', :typed ], '  [int] : 3'
    assert_split [ 'can', '', :typed ], '  [can] :'
    assert_split [ 'int', '3', :typed ], '  [ int ] : 3'
    assert_split [ 'strng', 'x', :typed ], '  [strng] : x'
  end

  def test_a_line_starting_with_a_colon_is_an_untyped_item
    assert_split [ 'untyped', 'with colon', :typed ], '  : with colon'
  end

  def test_a_quoted_line_is_the_text_inside
    assert_split [ 'untyped', '[x] done', :quoted ], '  "[x] done"'
    assert_split [ 'untyped', '# not a comment', :quoted ], "  '# not a comment'"
    assert_split [ 'untyped', '', :quoted ], '  ""'
    assert_split [ 'untyped', '"hi"', :quoted ], '  ""hi""'
  end

  def test_a_quote_at_one_end_only_is_bare
    assert_split [ 'untyped', '"half', :bare ], '  "half'
    assert_split [ 'untyped', %q("a'), :bare ], %q(  "a')
  end

  private

  def assert_split( expected, line )
    s = Gloo::Persist::ItemSplitter.new( line, 1 )
    type, value = s.split
    assert_equal expected, [ type, value, s.style ], line
  end

end
