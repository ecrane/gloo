require 'test_helper'

class TimerTest < BaseEngineTest

  def setup
    super
    # A clock with a time the test sets, and no thread: nothing sleeps.
    @time = 0.0
    @clock = Gloo::Exec::Clock.new( @engine.turns, now: -> { @time }, thread: false )
    @engine.instance_variable_set( :@clock, @clock )
  end

  # ---------------------------------------------------------------------
  #    The type
  # ---------------------------------------------------------------------

  def test_the_typename
    assert_equal 'timer', Gloo::Objs::Timer.typename
  end

  def test_find_type
    assert @dic.find_obj( 'timer' )
  end

  def test_doc_data
    data = Gloo::Objs::Timer.doc_data
    assert_equal 'timer', data[:name]
    refute_empty data[:errors]
  end

  def test_messages
    msgs = Gloo::Objs::Timer.messages
    %w[start stop restart running?].each { |m| assert_includes msgs, m }
  end

  def test_children_on_create
    @engine.parser.run 'create t as timer'
    t = timer
    assert t.find_child( 'every' )
    assert t.find_child( 'on_tick' )
  end

  # ---------------------------------------------------------------------
  #    Start, stop, restart, running?
  # ---------------------------------------------------------------------

  def test_not_running_at_first
    make_timer( 'every', '10' )
    refute timer.running?
    @engine.parser.run 'check t for running?'
    assert_equal false, @engine.heap.it.value
  end

  def test_start
    make_timer( 'every', '10' )
    @engine.parser.run 'tell t to start'
    assert timer.running?
    @engine.parser.run 'check t for running?'
    assert_equal true, @engine.heap.it.value
  end

  def test_start_leaves_it_alone
    make_timer( 'every', '10' )
    @engine.heap.it.set_to 'unchanged'
    @engine.parser.run 'tell t to start'
    assert_equal 'unchanged', @engine.heap.it.value
  end

  def test_a_second_start_warns_and_changes_nothing
    make_timer( 'every', '10', 'put n + 1 into n' )
    @engine.parser.run 'tell t to start'
    @time += 6
    warnings = capture_warnings { @engine.parser.run 'tell t to start' }
    assert_equal [ "Timer 't' is already running." ], warnings
    # Still due at 10, not 16.
    @time += 4
    assert_equal 1, @clock.check
  end

  def test_stop
    make_timer( 'every', '10' )
    @engine.parser.run 'tell t to start'
    @engine.parser.run 'tell t to stop'
    refute timer.running?
  end

  def test_stop_when_not_running_warns
    make_timer( 'every', '10' )
    warnings = capture_warnings { @engine.parser.run 'tell t to stop' }
    assert_equal [ "Timer 't' isn't running." ], warnings
  end

  def test_restart_starts_the_count_again
    make_timer( 'after', '10' )
    @engine.parser.run 'tell t to start'
    @time += 6
    @engine.parser.run 'tell t to restart'
    @time += 4
    assert_equal 0, @clock.check
    @time += 6
    assert_equal 1, @clock.check
  end

  def test_restart_a_stopped_timer_starts_it
    make_timer( 'every', '10' )
    warnings = capture_warnings { @engine.parser.run 'tell t to restart' }
    assert_empty warnings
    assert timer.running?
  end

  # ---------------------------------------------------------------------
  #    Ticks
  # ---------------------------------------------------------------------

  def test_every_runs_on_tick_each_time
    make_timer( 'every', '10', 'put n + 1 into n' )
    @engine.parser.run 'tell t to start'
    3.times { tick( 10 ) }
    assert_equal 3, n
    assert timer.running?
  end

  def test_after_runs_once_and_stops
    make_timer( 'after', '10', 'put n + 1 into n' )
    @engine.parser.run 'tell t to start'
    tick( 10 )
    tick( 10 )
    assert_equal 1, n
    refute timer.running?
  end

  def test_after_can_start_itself_again_in_on_tick
    make_timer( 'after', '10', [ 'put n + 1 into n', 'tell t to start' ] )
    @engine.parser.run 'tell t to start'
    tick( 10 )
    assert timer.running?
    tick( 10 )
    assert_equal 2, n
  end

  def test_every_can_stop_itself_in_on_tick
    make_timer( 'every', '10', [ 'put n + 1 into n', 'tell t to stop' ] )
    @engine.parser.run 'tell t to start'
    tick( 10 )
    tick( 10 )
    assert_equal 1, n
    refute timer.running?
  end

  def test_missed_ticks_merge
    make_timer( 'every', '10', 'put n + 1 into n' )
    @engine.parser.run 'tell t to start'
    [ 10, 10, 10 ].each do |s|
      @time += s
      @clock.check
    end
    @engine.run_queued
    assert_equal 1, n
  end

  def test_an_error_in_on_tick_is_reported_and_the_timer_goes_on
    make_timer( 'every', '10', 'show no.such.thing' )
    @engine.parser.run 'tell t to start'
    errors = capture_errors { tick( 10 ) }
    assert_equal 1, errors.size
    assert timer.running?
  end

  def test_a_reset_stops_timers
    make_timer( 'every', '10' )
    @engine.parser.run 'tell t to start'
    @engine.reset_state
    refute @clock.any?
  end

  # ---------------------------------------------------------------------
  #    Leaving the heap
  # ---------------------------------------------------------------------

  def test_unloading_its_container_stops_it
    t = started_timer_in( 'c.inner' )
    @engine.parser.run 'tell c to unload'
    refute @clock.scheduled?( t )
    refute @clock.any?
  end

  def test_unloading_the_timer_stops_it
    t = started_timer_in( 'c' )
    @engine.parser.run 'tell c.t to unload'
    refute @clock.scheduled?( t )
  end

  def test_deleting_its_container_s_children_stops_it
    t = started_timer_in( 'c.inner' )
    @engine.parser.run 'tell c to delete_children'
    refute @clock.scheduled?( t )
    refute @clock.any?
  end

  def test_a_stopped_timer_leaves_quietly
    started_timer_in( 'c' )
    @engine.parser.run 'tell c.t to stop'
    @engine.parser.run 'tell c to unload'
    refute @engine.error?
    refute @clock.any?
  end

  def test_reloading_its_file_stops_the_old_one
    require 'tmpdir'
    dir = Dir.mktmpdir
    File.write( File.join( dir, 'tick.gloo' ),
                "tick [can] :\n  t [timer] :\n    every [int] : 10\n    on_tick [script] :\n" )
    @engine.settings.override_project_path( "#{dir}/" )
    @engine.persist_man.load 'tick'
    @engine.parser.run 'tell tick.t to start'
    old = @engine.heap.root.find_child( 'tick' ).find_child( 't' )

    @engine.parser.run 'tell tick to reload'

    refute @clock.scheduled?( old )
    refute @clock.any?
  ensure
    FileUtils.remove_entry dir if dir
  end

  def test_moving_its_container_keeps_it_running
    t = started_timer_in( 'c' )
    @engine.parser.run 'create d as can'
    @engine.parser.run 'move c to d'
    assert @clock.scheduled?( t )
    tick( 10 )
    assert_equal 1, n
  end

  # ---------------------------------------------------------------------
  #    The interval
  # ---------------------------------------------------------------------

  def test_a_number_in_text_is_seconds
    assert_equal 30.0, interval_of( 'every', '30' )
  end

  def test_an_int_is_seconds
    make_timer( 'every', nil )
    @engine.parser.run 'create t.every as int : 45'
    assert_equal 45, started_interval
  end

  def test_an_alias_to_a_constant
    @engine.parser.run 'create rotate_seconds as int : 900'
    make_timer( 'every', nil )
    @engine.parser.run 'create t.every as alias : rotate_seconds'
    assert_equal 900, started_interval
  end

  def test_an_alias_to_text
    @engine.parser.run 'create rotate_every as string : "15 minutes"'
    make_timer( 'every', nil )
    @engine.parser.run 'create t.every as alias : rotate_every'
    assert_equal 900.0, started_interval
  end

  def test_a_fraction_of_a_second
    assert_equal 0.5, interval_of( 'every', '0.5' )
  end

  def test_minutes
    assert_equal 240.0, interval_of( 'after', '4 minutes' )
  end

  def test_one_hour
    assert_equal 3600.0, interval_of( 'every', '1 hour' )
  end

  def test_a_day
    assert_equal 86_400.0, interval_of( 'every', '1 day' )
  end

  # ---------------------------------------------------------------------
  #    Can't start
  # ---------------------------------------------------------------------

  def test_no_interval
    assert_start_err "Could not start timer 't': it has no after or every.", 'every', ''
  end

  def test_both_intervals
    make_timer( 'every', '10' )
    @engine.factory.create_string 'after', '5', timer
    errors = capture_errors { @engine.parser.run 'tell t to start' }
    assert_equal [ "Could not start timer 't': it has both after and every." ], errors
    refute timer.running?
  end

  def test_no_on_tick
    @engine.parser.run 'create u as timer'
    u = @engine.heap.root.find_child( 'u' )
    u.find_child( 'every' ).set_value '10'
    u.children.delete( u.find_child( 'on_tick' ) )
    errors = capture_errors { @engine.parser.run 'tell u to start' }
    assert_equal [ "Could not start timer 'u': it has no on_tick script." ], errors
    assert_equal false, @engine.heap.it.value
  end

  def test_zero
    assert_start_err "Could not start timer 't': the interval '0' must be more than 0 seconds.", 'every', '0'
  end

  def test_negative
    assert_start_err "Could not start timer 't': the interval '-2 minutes' must be more than 0 seconds.",
                     'every', '-2 minutes'
  end

  def test_a_fraction_with_a_unit
    assert_start_err "'1.5 hours' is not an amount like '1 day' or '3 months'.", 'every', '1.5 hours'
  end

  def test_an_unknown_unit
    assert_start_err "'3 eons' is not an amount like '1 day' or '3 months'.", 'every', '3 eons'
  end

  private

  #
  # Make timer t, with the interval child given (after or every) and an
  # on_tick script (a line, or a list of lines); and n, an int the
  # script can count with.
  #
  def make_timer( kind, value, on_tick = '' )
    @engine.parser.run 'create n as int : 0'
    @engine.parser.run 'create t as timer'
    t = timer
    t.children.delete( t.find_child( 'every' ) )
    @engine.factory.create_string kind, value, t unless value.nil?
    script = t.find_child( 'on_tick' )
    on_tick.is_a?( Array ) ? script.set_array_value( on_tick ) : script.set_value( on_tick )
  end

  #
  # An every-10-seconds timer named t, in the given container path
  # (made as needed), counting its ticks in n. Started; returned.
  #
  def started_timer_in( path )
    @engine.parser.run 'create n as int : 0'
    parts = path.split( '.' )
    parts.each_index { |i| @engine.parser.run "create #{parts[ 0..i ].join( '.' )} as can" }
    @engine.parser.run "create #{path}.t as timer"
    t = Gloo::Core::Pn.new( @engine, "#{path}.t" ).resolve
    t.find_child( 'every' ).set_value( '10' )
    t.find_child( 'on_tick' ).set_value( 'put n + 1 into n' )
    @engine.parser.run "tell #{path}.t to start"
    assert @clock.scheduled?( t )
    return t
  end

  #
  # The timer, t.
  #
  def timer
    return @engine.heap.root.find_child( 't' )
  end

  #
  # The value of n.
  #
  def n
    return @engine.heap.root.find_child( 'n' ).value
  end

  #
  # Move the time on, and run what came due.
  #
  def tick( seconds )
    @time += seconds
    @clock.check
    @engine.run_queued
  end

  #
  # The interval, in seconds, a timer with this child starts with.
  #
  def interval_of( kind, value )
    make_timer( kind, value )
    return started_interval
  end

  #
  # Start timer t, and say how long until it's due.
  #
  def started_interval
    @engine.parser.run 'tell t to start'
    refute @engine.error?
    return @clock.next_due_in
  end

  #
  # Starting a timer with this child reports this error, puts false in
  # it, and leaves the timer stopped.
  #
  def assert_start_err( msg, kind, value )
    make_timer( kind, value )
    errors = capture_errors { @engine.parser.run 'tell t to start' }
    assert_equal [ msg ], errors
    assert_equal false, @engine.heap.it.value
    refute timer.running?
  end

end
