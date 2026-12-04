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

end
