require 'test_helper'

#
# The clock, with a time the test sets and no thread: nothing sleeps.
#
class ClockTest < BaseTest

  def setup
    @time = 100.0
    @turns = Gloo::Exec::Turns.new
    @clock = Gloo::Exec::Clock.new( @turns, now: -> { @time }, thread: false )
    @ran = []
  end

  # ---------------------------------------------------------------------
  #    after: once
  # ---------------------------------------------------------------------

  def test_after_is_not_due_before_its_time
    @clock.after( :tea, 240 ) { @ran << :tea }
    @time += 239
    assert_equal 0, @clock.check
    refute @turns.queued?
  end

  def test_after_is_queued_when_due
    @clock.after( :tea, 240 ) { @ran << :tea }
    @time += 240
    assert_equal 1, @clock.check
    assert @turns.queued?
    assert_empty @ran
  end

  def test_after_runs_once_and_is_done
    @clock.after( :tea, 240 ) { @ran << :tea }
    @time += 240
    @clock.check
    @turns.run_queued
    assert_equal [ :tea ], @ran
    refute @clock.scheduled?( :tea )

    @time += 1000
    assert_equal 0, @clock.check
  end

  def test_after_can_schedule_itself_again_while_it_runs
    @clock.after( :tea, 10 ) do
      @ran << :tea
      @clock.after( :tea, 10 ) { @ran << :again }
    end
    @time += 10
    @clock.check
    @turns.run_queued
    assert @clock.scheduled?( :tea )

    @time += 10
    @clock.check
    @turns.run_queued
    assert_equal %i[tea again], @ran
  end

  # ---------------------------------------------------------------------
  #    every: repeats
  # ---------------------------------------------------------------------

  def test_every_repeats
    @clock.every( :refresh, 60 ) { @ran << @time }
    3.times do
      @time += 60
      @clock.check
      @turns.run_queued
    end
    assert_equal [ 160.0, 220.0, 280.0 ], @ran
    assert @clock.scheduled?( :refresh )
  end

  def test_every_is_due_again_the_interval_after_it_ran
    @clock.every( :refresh, 60 ) { @ran << @time }
    @time += 60
    @clock.check
    # It waits its turn for 25 seconds, then runs.
    @time += 25
    @turns.run_queued

    @time += 59
    assert_equal 0, @clock.check
    @time += 1
    assert_equal 1, @clock.check
  end

  def test_missed_ticks_merge
    @clock.every( :refresh, 10 ) { @ran << @time }
    # Something else runs for 35 seconds: due at 10, 20 and 30.
    [ 10, 10, 10, 5 ].each do |s|
      @time += s
      @clock.check
    end
    assert_equal 1, @turns.queued_count
    @turns.run_queued
    assert_equal [ 135.0 ], @ran
  end

  def test_slow_work_does_not_pile_up
    @clock.every( :slow, 1 ) { @time += 5 }
    @time += 1
    @clock.check
    @turns.run_queued
    # It ran for 5 seconds: one tick queued afterwards, not five.
    @time += 1
    assert_equal 1, @clock.check
    assert_equal 1, @turns.queued_count
  end

  def test_every_keeps_going_when_its_work_raises
    @clock.every( :refresh, 10 ) { raise Interrupt }
    @time += 10
    @clock.check
    assert_raises( Interrupt ) { @turns.run_queued }
    assert @clock.scheduled?( :refresh )
    @time += 10
    assert_equal 1, @clock.check
  end

  #
  # Turns that run work the moment it's added: the main thread running
  # a tick before the clock's thread, which queued it, carries on.
  #
  class EagerTurns
    def add( _key = nil )
      yield
      return true
    end
  end

  def test_every_keeps_going_when_it_runs_before_check_carries_on
    clock = Gloo::Exec::Clock.new( EagerTurns.new, now: -> { @time }, thread: false )
    clock.every( :refresh, 10 ) { @ran << @time }
    @time += 10
    clock.check
    assert_equal 10, clock.next_due_in

    @time += 10
    clock.check
    assert_equal [ 110.0, 120.0 ], @ran
  end

  # ---------------------------------------------------------------------
  #    Cancelling and replacing
  # ---------------------------------------------------------------------

  def test_cancel
    @clock.every( :refresh, 10 ) { @ran << :refresh }
    assert @clock.cancel( :refresh )
    refute @clock.scheduled?( :refresh )
    @time += 100
    assert_equal 0, @clock.check
  end

  def test_cancel_when_not_scheduled
    refute @clock.cancel( :nothing )
  end

  def test_cancelled_work_waiting_its_turn_does_not_run
    @clock.every( :refresh, 10 ) { @ran << :refresh }
    @time += 10
    @clock.check
    @clock.cancel( :refresh )
    @turns.run_queued
    assert_empty @ran
  end

  def test_cancel_from_inside_its_own_work
    @clock.every( :refresh, 10 ) do
      @ran << :refresh
      @clock.cancel( :refresh )
    end
    @time += 10
    @clock.check
    @turns.run_queued
    refute @clock.scheduled?( :refresh )
  end

  def test_replacing_starts_the_count_again
    @clock.after( :tea, 240 ) { @ran << :first }
    @time += 200
    @clock.after( :tea, 240 ) { @ran << :second }
    @time += 100
    assert_equal 0, @clock.check
    @time += 140
    @clock.check
    @turns.run_queued
    assert_equal [ :second ], @ran
  end

  def test_replaced_while_waiting_its_turn
    @clock.every( :refresh, 10 ) { @ran << :old }
    @time += 10
    @clock.check
    # Restarted while the old tick waits: the old one doesn't run, and
    # the new one is queued once the old key has left the queue.
    @clock.every( :refresh, 10 ) { @ran << :new }
    @time += 10
    assert_equal 0, @clock.check
    @turns.run_queued
    assert_equal 1, @clock.check
    @turns.run_queued
    assert_equal [ :new ], @ran
  end

  def test_two_timers_run_in_the_order_they_came_due
    @clock.every( :a, 10 ) { @ran << :a }
    @clock.every( :b, 5 ) { @ran << :b }
    @time += 5
    @clock.check
    @time += 5
    @clock.check
    @turns.run_queued
    assert_equal %i[b a], @ran
  end

  def test_clear
    @clock.every( :a, 10 ) {}
    @clock.after( :b, 10 ) {}
    @clock.clear
    refute @clock.any?
  end

  # ---------------------------------------------------------------------
  #    What's next
  # ---------------------------------------------------------------------

  def test_nothing_scheduled
    refute @clock.any?
    assert_nil @clock.next_due_in
  end

  def test_next_due_in
    @clock.every( :a, 10 ) {}
    @clock.after( :b, 4 ) {}
    assert @clock.any?
    assert_equal 4.0, @clock.next_due_in
    @time += 6
    assert_equal 0, @clock.next_due_in
  end

  def test_work_waiting_its_turn_is_not_next
    @clock.after( :b, 4 ) {}
    @time += 4
    @clock.check
    assert_nil @clock.next_due_in
    assert @clock.any?
  end

  # ---------------------------------------------------------------------
  #    The thread
  # ---------------------------------------------------------------------

  def test_the_thread_queues_work_on_real_time
    clock = Gloo::Exec::Clock.new( @turns )
    clock.after( :soon, 0.05 ) {}
    deadline = Time.now + 2
    sleep 0.01 until @turns.queued? || Time.now > deadline
    assert @turns.queued?
  ensure
    clock.stop
  end

end
