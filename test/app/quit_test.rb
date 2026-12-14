require 'test_helper'

#
# The one quit path: quit, the end of input, and the end of a script run
# all end in Engine#quit, which stops the timers and then the app.
#
class QuitTest < BaseEngineTest

  def test_the_end_of_input_ends_the_prompt_loop
    answers = [ 'create n as int : 5', nil ]
    @engine.platform.prompt.define_singleton_method( :ask ) { |*| answers.shift }
    @engine.loop
    refute @engine.running
    assert_equal 5, @engine.heap.root.find_child( 'n' ).value
  end

  def test_quit_stops_the_timers
    @engine.clock.every( :refresh, 60 ) {}
    @engine.turns.add( :tick ) {}
    @engine.quit
    refute @engine.clock.any?
    refute @engine.turns.queued?
  end

  def test_quit_stops_the_timers_before_the_app
    timers_left = nil
    app = @engine.factory.create_can( 'app', @engine.heap.root )
    clock = @engine.clock
    app.define_singleton_method( :start ) {}
    app.define_singleton_method( :stop ) { timers_left = clock.any? }
    @engine.start_running_app( app )
    @engine.clock.every( :refresh, 60 ) {}
    @engine.quit
    assert_equal false, timers_left
    refute @engine.app_running?
  end

  def test_quit_stops_the_clocks_thread
    @engine.clock.after( :soon, 60 ) {}
    thread = @engine.clock.instance_variable_get( :@thread )
    assert thread&.alive?
    @engine.quit
    thread.join( 1 )
    refute thread.alive?
  end

  # ---------------------------------------------------------------------
  #    quit inside a running app
  # ---------------------------------------------------------------------

  def test_quit_inside_a_blocking_app_stops_it
    app = blocking_app( 'quit' )
    @engine.start_running_app( app )
    assert_equal :stopped_while_running, app.instance_variable_get( :@ended )
    refute @engine.running
    refute @engine.app_running?
  end

  def test_quit_stops_a_blocking_app_once
    app = blocking_app( 'quit' )
    @engine.start_running_app( app )
    @engine.quit
    assert_equal 1, app.instance_variable_get( :@stops )
  end

  def test_an_app_that_has_started_is_stopped_by_quit_not_at_once
    # Like a web server: start returns, and the prompt goes on.
    stops = 0
    app = @engine.factory.create_can( 'app', @engine.heap.root )
    app.define_singleton_method( :start ) {}
    app.define_singleton_method( :stop ) { stops += 1 }
    @engine.start_running_app( app )

    @engine.parser.run 'quit'
    refute @engine.running
    assert @engine.app_running?
    assert_equal 0, stops

    @engine.quit
    assert_equal 1, stops
    refute @engine.app_running?
  end

  def test_an_app_that_stops_itself_after_its_loop_ends
    # The app's own start, ending, asks the engine to stop (as
    # gloo-desktop does): that's harmless.
    app = @engine.factory.create_can( 'app', @engine.heap.root )
    engine = @engine
    app.define_singleton_method( :start ) { engine.stop_running }
    app.define_singleton_method( :stop ) {}
    @engine.start_running_app( app )
    refute @engine.running
    refute @engine.app_running?
  end

  private

  #
  # An app object whose start runs the given command, then blocks (as a
  # shell's prompt or wx's loop does) until stop is called: it notes
  # whether it was stopped while start ran, and how often stop came.
  #
  def blocking_app( cmd )
    app = @engine.factory.create_can( 'app', @engine.heap.root )
    engine = @engine
    app.instance_variable_set( :@stops, 0 )
    app.define_singleton_method( :start ) do
      engine.parser.run cmd
      # The loop: it ends only when stop has been called.
      @ended = @stops.positive? ? :stopped_while_running : :never_stopped
    end
    app.define_singleton_method( :stop ) { @stops += 1 }
    return app
  end

end
