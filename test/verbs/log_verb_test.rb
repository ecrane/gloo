require 'test_helper'

class LogVerbTest < BaseEngineTest

  def test_the_keyword
    assert_equal 'log', Gloo::Verbs::Log.keyword
  end

  def test_the_keyword_shortcut
    assert_equal 'log', Gloo::Verbs::Log.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Log.doc_data
    assert_equal Gloo::Verbs::Log.keyword, data[:name]
    assert_equal Gloo::Verbs::Log.keyword_shortcut, data[:shortcut]
  end

  def test_writing_to_log
    @engine.parser.run 'log "hello from log"'
    assert_equal 'hello from log', @engine.heap.it.value
  end

  def test_clearing_the_log
    @engine.parser.run 'log clear'
    refute @engine.error?
  end

  def test_logging_puts_the_value_in_it
    capture_logged { @engine.parser.run 'log 3 + 4' }
    assert_equal 7, @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A failed expression: the partial value is logged, it is false
  # ---------------------------------------------------------------------

  def test_a_missing_object_puts_false_in_it
    @engine.heap.it.set_to 'before'
    capture_logged { @engine.parser.run 'log no_such_obj' }
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_a_failure_part_way_still_logs_the_partial_value
    logged = capture_logged { @engine.parser.run 'log 1 + no_such_obj' }
    assert @engine.error?
    assert_equal [ [ 1, Gloo::App::Log::DEBUG ] ], logged
    assert_equal false, @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    A failed level: logged at the default level, the value goes in it
  # ---------------------------------------------------------------------

  def test_a_failed_level_logs_at_the_default_level
    logged = capture_logged { @engine.parser.run "log 'x' as no_such_obj" }
    assert_equal [ [ 'x', Gloo::App::Log::DEBUG ] ], logged
  end

  def test_a_failed_level_puts_the_value_in_it
    capture_logged { @engine.parser.run "log 'x' as no_such_obj" }
    assert @engine.error?
    assert_equal 'x', @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    The level follows as; parens only group
  # ---------------------------------------------------------------------

  def test_logging_at_a_level
    logged = capture_logged { @engine.parser.run "log 'Started' as info" }
    assert_equal [ [ 'Started', 'info' ] ], logged
  end

  def test_logging_at_a_level_held_in_an_object
    @engine.parser.run 'create lvl as string : warn'
    logged = capture_logged { @engine.parser.run "log 'x' as lvl" }
    assert_equal [ [ 'x', 'warn' ] ], logged
  end

  def test_as_with_no_level_is_a_syntax_error
    logged = capture_logged { @engine.parser.run "log 'y' as" }
    assert_equal [ [ 'y', Gloo::App::Log::DEBUG ] ], logged
    assert_equal Gloo::Core::Error::SYNTAX, @engine.heap.error.kind
    assert_equal Gloo::Verbs::Log::MISSING_LEVEL_ERR, @engine.heap.error.value
    assert_equal 'y', @engine.heap.it.value
  end

  def test_as_inside_the_message_is_not_the_level
    logged = capture_logged { @engine.parser.run "log 'known as x'" }
    assert_equal [ [ 'known as x', Gloo::App::Log::DEBUG ] ], logged
  end

  def test_a_group_after_the_message_is_part_of_it
    logged = capture_logged { @engine.parser.run "log 'n: ' ( 2 + 3 )" }
    assert_equal [ [ 'n: 5', Gloo::App::Log::DEBUG ] ], logged
  end

  private

  #
  # Run the block and return what the log verb wrote, as
  # [ message, level ] pairs.
  #
  def capture_logged
    logged = []
    @engine.log.define_singleton_method( :write ) { |msg, level| logged << [ msg, level ] }
    yield
    return logged
  ensure
    @engine.log.singleton_class.send( :remove_method, :write )
  end

end
