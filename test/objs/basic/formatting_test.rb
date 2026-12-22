require 'test_helper'

#
# What the format message shares across the numbers and the dates: a
# format that can't be used, one with no place for the value, and commas.
#
class FormattingTest < BaseEngineTest

  # Each type, a value for it, and the format its error suggests.
  TYPES = {
    'integer' => [ '5', '%05d' ],
    'decimal' => [ '3.14159', '%.2f' ],
    'date' => [ '2026.03.14', '%Y-%m-%d' ],
    'time' => [ '10:30 am', '%H:%M:%S' ],
    'datetime' => [ '2026.03.14 10:30', '%Y-%m-%d %H:%M:%S' ]
  }.freeze

  #
  # Format a new object of the type; the errors and warnings logged.
  # it is true beforehand, so one left alone shows.
  #
  def format_new( type, value, fmt )
    @engine.parser.run "create x as #{type} : '#{value}'"
    @engine.heap.it.set_to true
    errors = nil
    warnings = capture_warnings do
      errors = capture_errors { @engine.parser.run "tell x to format #{fmt}" }
    end
    return errors, warnings
  end

  def test_a_format_that_is_not_text_is_an_error
    TYPES.each do |type, ( value, sample )|
      errors, = format_new( type, value, '1' )
      assert_equal [ "Could not format x: '1' is not a format like '#{sample}'." ], errors, type
      assert_equal false, @engine.heap.it.value, type
      @engine.heap.root.delete_children
    end
  end

  def test_a_format_ruby_cannot_read_is_an_error
    TYPES.each do |type, ( value, sample )|
      errors, = format_new( type, value, "'%'" )
      assert_equal [ "Could not format x: '%' is not a format like '#{sample}'." ], errors, type
      assert_equal false, @engine.heap.it.value, type
      @engine.heap.root.delete_children
    end
  end

  def test_a_number_format_wanting_two_values_is_an_error
    errors, = format_new( 'integer', '5', "'%d %d'" )
    assert_equal 1, errors.size
    assert_equal false, @engine.heap.it.value
  end

  def test_the_value_is_left_as_it_is
    format_new( 'integer', '5', "'%'" )
    assert_equal 5, @engine.heap.root.find_child( 'x' ).value
  end

  def test_a_number_format_with_no_place_for_the_value_warns
    { 'integer' => '5', 'decimal' => '2.5' }.each do |type, value|
      errors, warnings = format_new( type, value, "'abc'" )
      assert_empty errors
      assert_equal [ "x: the format 'abc' has no place for the value." ], warnings
      assert_equal 'abc', @engine.heap.it.value
      @engine.heap.root.delete_children
    end
  end

  def test_a_percent_sign_is_not_a_place_for_the_value
    _, warnings = format_new( 'integer', '5', "'100%%'" )
    assert_equal 1, warnings.size
    assert_equal '100%', @engine.heap.it.value
  end

  def test_a_place_and_a_percent_sign_do_not_warn
    _, warnings = format_new( 'integer', '5', "'%d%%'" )
    assert_empty warnings
    assert_equal '5%', @engine.heap.it.value
  end

  def test_a_date_format_that_is_only_text_does_not_warn
    errors, warnings = format_new( 'date', '2026.03.14', "'abc'" )
    assert_empty errors + warnings
    assert_equal 'abc', @engine.heap.it.value
  end

  def test_commas
    { '0' => '0', '100' => '100', '1000' => '1,000', '123456' => '123,456', '1234567' => '1,234,567',
      '-1' => '-1', '-100' => '-100', '-1000' => '-1,000', '-123456' => '-123,456' }.each do |value, text|
      format_new( 'integer', value, '' )
      assert_equal text, @engine.heap.it.value
      @engine.heap.root.delete_children
    end
  end

  def test_commas_in_a_decimal
    { '100.5' => '100.5', '-100.5' => '-100.5', '-123456.789' => '-123,456.789', '1234.5' => '1,234.5' }.each do |value, text|
      format_new( 'decimal', value, '' )
      assert_equal text, @engine.heap.it.value
      @engine.heap.root.delete_children
    end
  end

end
