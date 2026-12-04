require 'test_helper'

#
# The Reline hook leaves the prompt when work (a timer tick) is queued,
# and the prompt runs it and asks again. How it looks at a terminal is
# checked by hand; these check the wiring, and that Reline still has
# the internals the hook uses, so a Reline upgrade fails here instead
# of at the prompt.
#
class RelineHookTest < BaseEngineTest

  def setup
    super
    @prompt = @engine.platform.prompt

    # Never clear or redraw the terminal the tests run in.
    Gloo::App::RelineHook.singleton_class.alias_method( :real_terminal?, :terminal? )
    Gloo::App::RelineHook.define_singleton_method( :terminal? ) { false }
  end

  def teardown
    Gloo::App::Prompt.waiting = nil
    Gloo::App::RelineHook.singleton_class.alias_method( :terminal?, :real_terminal? )
  end

  # ---------------------------------------------------------------------
  #    Reline internals the hook uses
  # ---------------------------------------------------------------------

  def test_the_hook_is_on_reline_line_editor
    assert_includes Reline::LineEditor.ancestors, Gloo::App::RelineHook
  end

  def test_reline_still_calls_handle_signal_while_waiting
    # Each input back end calls it from its wait for a key.
    %w[ansi dumb windows].each do |io|
      path = File.join( reline_dir, 'io', "#{io}.rb" )
      assert_includes File.read( path ), 'handle_signal', "#{io}.rb"
    end
  end

  def test_reline_line_editor_still_has_what_the_hook_uses
    editor = Reline::LineEditor.new( Reline.core.config )
    assert editor.respond_to?( :handle_signal ), 'handle_signal'

    editor.reset( '> ' )
    screen = editor.instance_variable_get( :@rendered_screen )
    assert screen, '@rendered_screen'
    assert screen.respond_to?( :base_y= ), 'base_y='
    assert screen.respond_to?( :cursor_y ), 'cursor_y'
  end

  def test_reline_io_still_moves_the_cursor
    io = Reline::IOGate
    %i[move_cursor_up move_cursor_column cursor_pos].each do |m|
      assert io.respond_to?( m ), m.to_s
    end
  end

  def test_reline_still_keeps_the_line_after_leaving_it
    %i[line_buffer point point= insert_text pre_input_hook=].each do |m|
      assert Reline.respond_to?( m ), m.to_s
    end
  end

  # ---------------------------------------------------------------------
  #    Running queued work at the prompt
  # ---------------------------------------------------------------------

  def test_the_engine_wires_the_prompt
    assert_same @engine.turns, @prompt.turns
    assert @prompt.on_idle
  end

  def test_the_prompt_is_left_when_work_is_queued
    @engine.turns.add {}
    Gloo::App::Prompt.waiting = @prompt
    assert_raises( Gloo::App::Prompt::WorkDue ) do
      Reline::LineEditor.new( Reline.core.config ).handle_signal
    end
  end

  def test_the_prompt_is_kept_when_nothing_is_queued
    Gloo::App::Prompt.waiting = @prompt
    Reline::LineEditor.new( Reline.core.config ).handle_signal
    pass
  end

  def test_nothing_happens_when_no_prompt_waits
    @engine.turns.add {}
    Reline::LineEditor.new( Reline.core.config ).handle_signal
    assert @engine.turns.queued?
  end

  def test_ask_runs_the_work_and_asks_again_with_what_was_typed
    ran = false
    @engine.turns.add { ran = true }
    typed_again = nil
    answer = with_readline( -> { raise Gloo::App::Prompt::WorkDue },
                            -> { typed_again = @inserted; 'done' } ) do
      @prompt.ask( '>' )
    end
    assert ran
    assert_equal 'done', answer
    assert_equal 'half typ', typed_again
  end

  def test_the_prompt_is_not_left_again_while_its_work_runs
    left_again = nil
    @engine.turns.add do
      @engine.turns.add {}
      # A prompt inside the work: more work waits till it's done.
      Gloo::App::Prompt.waiting = @prompt
      @prompt.leave_for_work( nil )
      left_again = false
    end
    with_readline( -> { raise Gloo::App::Prompt::WorkDue }, -> { 'x' } ) do
      @prompt.ask( '>' )
    end
    assert_equal false, left_again
    assert @engine.turns.queued?
  end

  def test_queued_work_runs_in_its_turn
    inside = nil
    @engine.turns.add { inside = @engine.turns.mine? }
    with_readline( -> { raise Gloo::App::Prompt::WorkDue }, -> { 'x' } ) do
      @prompt.ask( '>' )
    end
    assert inside
  end

  def test_ctrl_c_in_queued_work_is_stopped_there
    @engine.turns.add { raise Interrupt }
    warnings = capture_warnings do
      with_readline( -> { raise Gloo::App::Prompt::WorkDue }, -> { 'x' } ) do
        assert_equal 'x', @prompt.ask( '>' )
      end
    end
    assert @engine.interrupted?
    assert_equal 1, warnings.size
  end

  def test_read_line_shows_the_prompt_as_given
    shown = []
    with_readline( -> { 'x' }, -> { 'y' } ) do
      Reline.singleton_class.alias_method( :__stub_readline, :readline )
      Reline.define_singleton_method( :readline ) { |text, *rest| shown << text; __stub_readline( text, *rest ) }
      @prompt.read_line( 'cli> ' )
      @prompt.ask( 'gloo >' )
    ensure
      Reline.singleton_class.send( :remove_method, :__stub_readline )
    end
    assert_equal [ 'cli> ', 'gloo > ' ], shown
  end

  def test_read_line_leaves_for_work_too
    ran = false
    @engine.turns.add { ran = true }
    answer = with_readline( -> { raise Gloo::App::Prompt::WorkDue }, -> { 'done' } ) do
      @prompt.read_line( 'cli> ' )
    end
    assert ran
    assert_equal 'done', answer
  end

  def test_engine_runs_queued_work
    @engine.parser.run 'create n as int : 0'
    @engine.turns.add( :tick ) { @engine.parser.run 'put n + 1 into n' }
    @engine.turns.add( :tick ) { @engine.parser.run 'put n + 1 into n' }
    @engine.run_queued
    assert_equal 1, @engine.heap.root.find_child( 'n' ).value
  end

  private

  #
  # Stand in for Reline while the block runs: each readline call runs
  # the next step. Before each one, "half typ" is in the line buffer,
  # as if typed; @inserted is what the prompt put back in the line.
  #
  def with_readline( *steps )
    prompt_test = self
    real = %i[readline line_buffer point].to_h { |m| [ m, Reline.method( m ) ] }
    Reline.define_singleton_method( :readline ) do |*|
      prompt_test.instance_variable_set( :@inserted, nil )
      Reline.pre_input_hook&.call
      steps.shift.call
    end
    Reline.define_singleton_method( :line_buffer ) { 'half typ' }
    Reline.define_singleton_method( :point ) { 4 }
    real_insert = Reline.method( :insert_text )
    real_point_set = Reline.method( :point= )
    Reline.define_singleton_method( :insert_text ) { |t| prompt_test.instance_variable_set( :@inserted, t ) }
    Reline.define_singleton_method( :point= ) { |_| }
    yield
  ensure
    real.each { |m, meth| Reline.define_singleton_method( m, meth ) }
    Reline.define_singleton_method( :insert_text, real_insert )
    Reline.define_singleton_method( :point=, real_point_set )
  end

  #
  # The folder of the Reline gem in use.
  #
  def reline_dir
    return File.dirname( Reline::LineEditor.instance_method( :reset ).source_location.first )
  end

end
