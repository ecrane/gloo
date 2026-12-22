require 'test_helper'

#
# Comparing booleans: = and != read the other side as true or false,
# whichever side it's on; <, >, <= and >= have no answer.
#
class OpBooleanTest < BaseEngineTest

  # [ a boolean, what's compared with it, are they equal? ]
  PAIRS = [
    [ 'true', 'true', true ],
    [ 'true', 'false', false ],
    [ 'false', 'false', true ],
    [ 'true', "'true'", true ],
    [ 'true', "'TRUE'", true ],
    [ 'true', "'t'", true ],
    [ 'true', "'false'", false ],
    [ 'false', "'false'", true ],
    [ 'false', "'f'", true ],
    [ 'false', "''", true ],
    [ 'true', "''", false ],
    [ 'true', "'abc'", false ],
    [ 'false', "'abc'", false ],
    [ 'true', '1', true ],
    [ 'true', '5', true ],
    [ 'true', '0', false ],
    [ 'false', '0', true ],
    [ 'false', '1', false ],
    [ 'true', '1.5', true ],
    [ 'false', '0.0', true ]
  ].freeze

  #
  # Work out an expression; the answer, checking nothing was logged.
  #
  def answer( expr )
    warnings = nil
    errors = capture_errors do
      warnings = capture_warnings { @engine.parser.run "eval #{expr}" }
    end
    assert_empty errors + warnings, expr
    return @engine.heap.it.value
  end

  def test_equal_either_way_round
    PAIRS.each do |bool, other, same|
      assert_equal same, answer( "#{bool} = #{other}" ), "#{bool} = #{other}"
      assert_equal same, answer( "#{other} = #{bool}" ), "#{other} = #{bool}"
      assert_equal same, answer( "#{bool} == #{other}" ), "#{bool} == #{other}"
    end
  end

  def test_not_equal_is_the_opposite_either_way_round
    PAIRS.each do |bool, other, same|
      assert_equal !same, answer( "#{bool} != #{other}" ), "#{bool} != #{other}"
      assert_equal !same, answer( "#{other} != #{bool}" ), "#{other} != #{bool}"
    end
  end

  def test_objects
    @engine.parser.run 'create b as bool : true'
    @engine.parser.run 'create s as string : true'
    @engine.parser.run 'create u as untyped'
    assert_equal true, answer( 'b = s' )
    assert_equal true, answer( 's = b' )
    assert_equal false, answer( 'b = u' )
    assert_equal true, answer( 'u = false' )
  end

  def test_a_date_is_neither
    op = Gloo::Expr::OpEq.new
    refute op.perform( true, Time.now )
    refute op.perform( Time.now, false )
    assert Gloo::Expr::OpIneq.new.perform( Time.now, false )
  end

  def test_text_is_still_compared_as_text
    assert_equal false, answer( "'true' = 'TRUE'" )
    assert_equal false, answer( "'t' = 'true'" )
    assert_equal false, answer( "'true' = 1" )
  end

  def test_order_is_false_with_a_warning
    %w[< > <= >=].each do |op|
      [ "true #{op} false", "1 #{op} true", "true #{op} 1", "'a' #{op} false" ].each do |expr|
        warnings = nil
        errors = capture_errors do
          warnings = capture_warnings { @engine.parser.run "eval #{expr}" }
        end
        assert_empty errors, expr
        assert_equal 1, warnings.size, expr
        assert_match( /can't be put in order/, warnings.first )
        assert_equal false, @engine.heap.it.value, expr
      end
    end
  end

end
