require 'test_helper'

# The logical words: and, or, not.
class LogicalTest < BaseEngineTest

  # A few objects to ask about.
  def setup
    super
    @engine.parser.run 'create yes as bool : true'
    @engine.parser.run 'create no as bool : false'
    @engine.parser.run 'create n as int : 5'
    @engine.parser.run 'create name as string : Ann'
    @engine.parser.run 'create blank as string'
    @engine.heap.error.clear
  end

  # Work out the expression written in the text.
  def eval_text( text )
    return Gloo::Expr::Expression.new( @engine, Gloo::Core::Tokens.new( text ).tokens ).evaluate
  end

  # Each expression, and its value, with no errors or warnings.
  def assert_values( values )
    values.each do |text, value|
      warnings = capture_warnings { assert_equal( value, eval_text( text ), text ) }
      assert_empty warnings, text
      refute @engine.error?, text
    end
  end

  # What's reported when the text is worked out.
  def error_of( text )
    @engine.heap.error.clear
    eval_text( text )
    return @engine.heap.error.value
  end

  def test_and
    assert_values 'yes and yes' => true, 'yes and no' => false,
      'no and yes' => false, 'no and no' => false,
      'true and true' => true, 'true and false' => false
  end

  def test_or
    assert_values 'yes or yes' => true, 'yes or no' => true,
      'no or yes' => true, 'no or no' => false
  end

  def test_not
    assert_values 'not yes' => false, 'not no' => true,
      'not not yes' => true, 'not blank' => true, 'not 0' => true
  end

  def test_comparisons_need_no_parentheses
    assert_values 'n > 1 and n > 2' => true, 'n > 1 and n > 9' => false,
      'n > 9 or n = 5' => true, "name = 'Ann' and n + 1 = 6" => true,
      "name = 'Bob' or name = 'Cy' or name = 'Ann'" => true
  end

  def test_not_turns_around_up_to_the_next_word
    assert_values 'not n = 5' => false, 'not n = 5 or yes' => true,
      'not no and yes' => true, 'yes and not n > 9' => true,
      'yes = not no' => true
  end

  # and and or are equal: a or b and c is ( a or b ) and c.
  def test_left_to_right
    assert_values 'yes or yes and no' => false,
      'yes or ( yes and no )' => true, 'no and no or yes' => true
  end

  def test_in_groups
    assert_values 'not ( yes and no )' => true,
      '( n > 1 ) and ( n > 2 )' => true, '(yes or no) and (no or yes)' => true
  end

  # By the rule for conditions: numbers, text and blank count too.
  def test_the_answer_is_always_true_or_false
    assert_values 'yes and n' => true, 'yes and 0' => false,
      'n or no' => true, 'blank or no' => false, "blank or 'true'" => true
  end

  def test_text_that_is_neither_warns
    warnings = capture_warnings { assert_equal false, eval_text( 'blank or name' ) }
    assert_equal [ "'Ann' is not true or false; using false." ], warnings
    warnings = capture_warnings { assert_equal false, eval_text( "yes and ' text'" ) }
    assert_equal [ "' text' is not true or false; using false." ], warnings
  end

  def test_and_still_joins_after_anything_else
    assert_values "name and ' ' and name" => 'Ann Ann', '2 and 3' => 5,
      "'is it? ' and yes" => 'is it? true', "'a' and 2 + 3" => 'a23',
      "blank and 'x'" => 'x', "'true' and 'x'" => 'truex',
      "name and '!' = 'Ann!'" => true
  end

  def test_plus_and_no_operator_still_join_true_and_false
    assert_values "yes + ' text'" => 'true text', "yes ' text'" => 'true text'
  end

  # The right side isn't worked out once the answer is known.
  def test_stops_once_the_answer_is_known
    assert_values 'no and no.such.obj' => false, 'yes or no.such.obj' => true,
      'no and 1 / 0 > 2' => false, 'no and no.such.obj or yes' => true,
      'yes or no.such.obj and yes' => true
  end

  # The left side is a call: it runs once.
  def test_the_left_side_is_worked_out_once
    calls = 0
    call = Gloo::Expr::Call.new( @engine, '~>( f )' )
    call.define_singleton_method( :value ) { calls += 1; true }
    and_op = Gloo::Core::Op.create_op( 'and' )
    assert_equal true, Gloo::Expr::Expression.new( @engine, [] ).work_out( [ call, and_op, call ] )
    assert_equal 2, calls
  end

  def test_an_error_on_either_side_is_reported_once
    [ 'no.such.obj or yes', 'no.such.obj > 1 and yes', 'yes and no.such.obj',
      'no or no.such.obj', 'not no.such.obj', 'yes and not no.such.obj' ].each do |text|
      @engine.heap.error.clear
      eval_text( text )
      assert_equal 1, @engine.heap.error.error_count, text
      assert_match( /no\.such\.obj/, @engine.heap.error.value, text )
    end
  end

  def test_a_missing_side_is_a_syntax_error
    { 'yes and' => 'and', 'yes or' => 'or', 'or yes' => 'or', 'not' => 'not',
      'yes and or no' => 'and', 'yes and not' => 'not' }.each do |text, word|
      assert_equal "Operator '#{word}' is missing a value.", error_of( text ), text
      assert_equal Gloo::Core::Error::SYNTAX, @engine.heap.error.kind
    end
  end

  # These used to be a Ruby error.
  def test_a_number_with_true_or_false
    { '5 + true' => '+', '5 - yes' => '-', '5 * true' => '*', '5 / true' => '/',
      'n and yes' => 'and' }.each do |text, op|
      assert_equal "Operator '#{op}' can't be used with 'true'.", error_of( text ), text
    end
  end

  def test_the_words_are_never_objects
    @engine.parser.run 'create or as string : x'
    assert_values 'no or yes' => true
  end

  def test_in_if_unless_and_put
    @engine.parser.run 'create out as string'
    @engine.parser.run "if n > 1 and name = 'Ann' then put 'both' into out"
    assert_equal 'both', @engine.heap.root.find_child( 'out' ).value
    @engine.parser.run "unless no or n = 9 do put 'neither' into out"
    assert_equal 'neither', @engine.heap.root.find_child( 'out' ).value
    @engine.parser.run 'put not n = 5 into no'
    assert_equal false, @engine.heap.root.find_child( 'no' ).value
  end

  # A command with an error in its condition runs neither side.
  def test_an_error_abandons_the_line
    @engine.parser.run 'create out as string'
    @engine.parser.run "if yes and no.such.obj then put 'a' into out else put 'b' into out"
    assert_equal '', @engine.heap.root.find_child( 'out' ).value.to_s
  end

end
