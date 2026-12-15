require 'test_helper'

class TurnsTest < BaseTest

  def setup
    @turns = Gloo::Exec::Turns.new
  end

  # ---------------------------------------------------------------------
  #    The turn
  # ---------------------------------------------------------------------

  def test_nobody_has_the_turn_at_first
    refute @turns.taken?
    refute @turns.mine?
  end

  def test_take_holds_the_turn_while_the_block_runs
    inside = nil
    @turns.take { inside = @turns.mine? }
    assert inside
    refute @turns.taken?
  end

  def test_take_returns_what_the_block_returns
    assert_equal 7, @turns.take { 7 }
  end

  def test_a_nested_take_goes_straight_on
    order = []
    @turns.take do
      order << :outer
      @turns.take { order << :inner }
      order << :still_mine if @turns.mine?
    end
    assert_equal %i[outer inner still_mine], order
    refute @turns.taken?
  end

  def test_the_turn_is_let_go_when_the_block_raises
    assert_raises( RuntimeError ) { @turns.take { raise 'boom' } }
    refute @turns.taken?
  end

  def test_another_thread_waits_for_the_turn
    order = Queue.new
    holding = Queue.new
    release = Queue.new

    holder = Thread.new do
      @turns.take do
        holding << true
        release.pop
        order << :first
      end
    end
    holding.pop

    waiter = Thread.new { @turns.take { order << :second } }
    # The waiter can't get in while the holder has the turn.
    sleep 0.05
    assert order.empty?

    release << true
    [ holder, waiter ].each( &:join )
    assert_equal :first, order.pop
    assert_equal :second, order.pop
  end

  def test_give_up_lets_another_thread_take_the_turn
    ran = Queue.new
    @turns.take do
      @turns.give_up do
        refute @turns.taken?
        Thread.new { @turns.take { ran << :other } }.join
      end
      # Taken back, at the same depth.
      assert @turns.mine?
    end
    assert_equal :other, ran.pop
    refute @turns.taken?
  end

  def test_give_up_keeps_the_nested_depth
    @turns.take do
      @turns.take do
        @turns.give_up { refute @turns.mine? }
        assert @turns.mine?
      end
      # The inner take ended; the outer one still has the turn.
      assert @turns.mine?
    end
    refute @turns.taken?
  end

  def test_ctrl_c_while_the_turn_is_given_up_takes_it_back
    # Ctrl-C at a prompt a script is waiting at.
    @turns.take do
      @turns.take do
        assert_raises( Interrupt ) { @turns.give_up { raise Interrupt } }
        assert @turns.mine?
      end
      assert @turns.mine?
    end
    refute @turns.taken?
  end

  def test_give_up_without_the_turn_just_runs_the_block
    assert_equal 3, @turns.give_up { 3 }
    refute @turns.taken?
  end

  def test_work_can_take_the_turn_while_it_is_given_up
    inside = nil
    @turns.take do
      @turns.give_up do
        @turns.take { inside = @turns.mine? }
      end
    end
    assert inside
  end

  # ---------------------------------------------------------------------
  #    Queued work
  # ---------------------------------------------------------------------

  def test_nothing_is_queued_at_first
    refute @turns.queued?
    assert_equal 0, @turns.run_queued
  end

  def test_queued_work_runs_in_order
    order = []
    @turns.add { order << 1 }
    @turns.add { order << 2 }
    @turns.add { order << 3 }
    assert_equal 3, @turns.run_queued
    assert_equal [ 1, 2, 3 ], order
    refute @turns.queued?
  end

  def test_work_with_a_key_already_waiting_is_not_added_again
    ran = 0
    assert @turns.add( :tick ) { ran += 1 }
    refute @turns.add( :tick ) { ran += 1 }
    refute @turns.add( :tick ) { ran += 1 }
    assert_equal 1, @turns.queued_count

    @turns.run_queued
    assert_equal 1, ran
  end

  def test_a_key_can_be_added_again_once_it_has_run
    @turns.add( :tick ) {}
    @turns.run_queued
    assert @turns.add( :tick ) {}
  end

  def test_different_keys_are_both_queued
    @turns.add( :tea ) {}
    @turns.add( :refresh ) {}
    assert_equal 2, @turns.queued_count
  end

  def test_work_without_a_key_is_never_merged
    @turns.add {}
    @turns.add {}
    assert_equal 2, @turns.queued_count
  end

  def test_queued_work_runs_in_its_turn
    inside = nil
    @turns.add { inside = @turns.mine? }
    @turns.run_queued
    assert inside
  end

  def test_work_queued_while_running_waits_for_the_next_call
    order = []
    @turns.add do
      order << :first
      @turns.add { order << :second }
    end
    assert_equal 1, @turns.run_queued
    assert_equal %i[first], order

    assert_equal 1, @turns.run_queued
    assert_equal %i[first second], order
  end

  def test_work_can_be_queued_from_another_thread
    Thread.new { @turns.add( :tick ) {} }.join
    assert @turns.queued?
  end

  def test_clear_queue_drops_waiting_work
    @turns.add {}
    @turns.add( :tick ) {}
    @turns.clear_queue
    refute @turns.queued?
  end

end
