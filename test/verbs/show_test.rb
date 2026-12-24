require 'test_helper'

class ShowTest < BaseEngineTest

  def test_the_keyword
    assert_equal 'show', Gloo::Verbs::Show.keyword
  end

  def test_the_keyword_shortcut
    assert_equal 'print', Gloo::Verbs::Show.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Show.doc_data
    assert_equal Gloo::Verbs::Show.keyword, data[:name]
    assert_equal Gloo::Verbs::Show.keyword_shortcut, data[:shortcut]
  end

  def test_showing_a_string_literal
    v = @engine.parser.parse_immediate 'show "me"'
    v.run
    assert_equal 'me', @engine.heap.it.value
  end

  def test_showing_with_string_concat
    v = @engine.parser.parse_immediate 'show "me" "too"'
    v.run
    assert_equal 'metoo', @engine.heap.it.value
  end

  def test_showing_with_some_math
    v = @engine.parser.parse_immediate 'show 2 + 5'
    v.run
    assert_equal 7, @engine.heap.it.value
  end

  def test_showing_with_some_math_three_factor
    v = @engine.parser.parse_immediate 'show 3 + 9 + 1'
    v.run
    assert_equal 13, @engine.heap.it.value
  end

  def test_showing_an_object_value
    v = @engine.parser.parse_immediate 'create x : "boo"'
    v.run
    v = @engine.parser.parse_immediate 'show x'
    v.run
    assert_equal 'boo', @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A failed expression: the partial value is shown, it is false
  # ---------------------------------------------------------------------

  def test_a_missing_object_puts_false_in_it
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'show no_such_obj'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_a_failure_part_way_still_shows_the_partial_value
    shown = capture_shown { @engine.parser.run 'show 1 + no_such_obj' }
    assert @engine.error?
    assert_equal [ '1' ], shown
    assert_equal false, @engine.heap.it.value
  end

  def test_a_failure_at_the_start_puts_false_in_it
    @engine.parser.run 'show no_such_obj + 1'
    assert_equal false, @engine.heap.it.value
  end

  def test_a_failed_inline_invoke_puts_false_in_it
    @engine.parser.run 'load ctrl/invoke'
    @engine.parser.run 'show invoke( add 3 4 5 )'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A failed color: the value is shown plain, and goes in it
  # ---------------------------------------------------------------------

  def test_a_failed_color_shows_the_value_without_color
    shown = capture_shown { @engine.parser.run "show 'x' in no_such_obj" }
    assert_equal [ 'x' ], shown
  end

  def test_a_failed_color_puts_the_value_in_it
    @engine.parser.run "show 'x' in no_such_obj"
    assert_equal 'x', @engine.heap.it.value
  end

  def test_a_failed_color_reports_the_problem_not_a_crash
    exceptions = []
    @engine.define_singleton_method( :handle_exception ) { |ex| exceptions << ex }
    @engine.parser.run "show 'x' in no_such_obj"
    assert_equal Gloo::Core::NotFound.object( 'no_such_obj' ), @engine.heap.error.value
    assert_empty exceptions, 'expected no Ruby exception (it was nil.to_sym)'
  end

  def test_showing_a_group
    @engine.parser.run 'show 2 * ( 3 + 4 )'
    assert_equal 14, @engine.heap.it.value

    @engine.parser.run 'show ( 1 + 2 ) * 3'
    assert_equal 9, @engine.heap.it.value
  end

  def test_a_group_then_a_colour
    @engine.parser.run 'show ( 1 + 2 ) in white'
    assert_equal 3, @engine.heap.it.value
    refute @engine.error?
  end

  # ---------------------------------------------------------------------
  #    The color follows in; parens only group
  # ---------------------------------------------------------------------

  def test_a_group_after_a_label_is_part_of_the_value
    shown = capture_shown { @engine.parser.run "show 'total: ' ( 2 + 3 )" }
    assert_equal [ 'total: 5' ], shown
    refute @engine.error?
  end

  def test_showing_in_a_color
    shown = capture_shown { @engine.parser.run "show 'Done' in green" }
    assert_equal [ @engine.platform.get_colorized_string( 'Done', :green ) ], shown
    assert_equal 'Done', @engine.heap.it.value
  end

  def test_showing_in_a_color_held_in_an_object
    @engine.parser.run 'create c as string : yellow'
    shown = capture_shown { @engine.parser.run "show 'x' in c" }
    assert_equal [ @engine.platform.get_colorized_string( 'x', :yellow ) ], shown
  end

  def test_in_inside_the_text_is_not_the_color
    shown = capture_shown { @engine.parser.run "show 'went in'" }
    assert_equal [ 'went in' ], shown
  end

  def test_a_number_as_the_color_is_reported_and_shown_plain
    @engine.parser.run 'create n as int : 5'
    exceptions = []
    @engine.define_singleton_method( :handle_exception ) { |ex| exceptions << ex }
    shown = capture_shown { @engine.parser.run "show 'x' in n" }
    assert_equal [ 'x' ], shown
    assert_empty exceptions, 'expected no Ruby exception (it was 5.to_sym)'
    assert_equal format( Gloo::Verbs::Show::NOT_A_COLOR_ERR, 5 ), @engine.heap.error.value
  end

  def test_a_word_that_is_not_a_color_is_reported
    @engine.parser.run 'create c as string : plaid'
    shown = capture_shown { @engine.parser.run "show 'x' in c" }
    assert_equal [ 'x' ], shown
    assert_equal format( Gloo::Verbs::Show::NOT_A_COLOR_ERR, 'plaid' ), @engine.heap.error.value
  end

  def test_in_with_no_color_is_a_syntax_error
    shown = capture_shown { @engine.parser.run "show 'x' in" }
    assert_equal [ 'x' ], shown
    assert_equal Gloo::Core::Error::SYNTAX, @engine.heap.error.kind
    assert_equal Gloo::Verbs::Show::MISSING_COLOR_ERR, @engine.heap.error.value
    assert_equal 'x', @engine.heap.it.value
  end

  def test_the_old_group_color_is_now_part_of_the_value
    shown = capture_shown { @engine.parser.run "show 'Done' ( 'green' )" }
    assert_equal [ 'Donegreen' ], shown
  end

  def test_unbalanced_parens_are_a_syntax_error
    [ 'show ( 1 + 2', 'show 1 + 2 )' ].each do |cmd|
      @engine.heap.error.clear
      @engine.parser.run cmd
      assert_equal Gloo::Core::Error::SYNTAX, @engine.heap.error.kind, cmd
      assert_equal 3, @engine.heap.it.value, cmd
    end
  end

  private

  #
  # Run the block and return what it showed, one entry per show.
  #
  def capture_shown
    shown = []
    @engine.log.define_singleton_method( :show ) { |msg, *_| shown << msg.to_s }
    yield
    return shown
  ensure
    @engine.log.singleton_class.send( :remove_method, :show )
  end

end
