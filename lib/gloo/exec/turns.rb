# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Turns: only one script runs at a time.
#
# Everything that runs gloo goes through the Runner, which takes its
# turn here. Only the outermost run on a thread waits for the turn; a
# nested run (run x, a function, a timer tick while a prompt waits) is
# already inside it. Waiting for typed input gives the turn up.
#
# Work that comes due while someone else has the turn (a timer tick)
# is queued, in order, and run later on the main thread. Work with a
# key that is already waiting isn't added again: that's how missed
# ticks merge.
#

module Gloo
  module Exec
    class Turns

      #
      # Set up with no one holding the turn and nothing queued.
      #
      def initialize
        @lock = Mutex.new
        @owner = nil
        @depth = 0

        @queue = []
        @queue_lock = Mutex.new
      end


      # ---------------------------------------------------------------------
      #    The turn
      # ---------------------------------------------------------------------

      #
      # Run the block in its turn, waiting for it if another thread has
      # it. A run nested inside this thread's turn goes straight on.
      # Returns what the block returns.
      #
      def take
        return nested { yield } if mine?

        @lock.synchronize do
          @owner = Thread.current
          @depth = 1
          begin
            return yield
          ensure
            @owner = nil
            @depth = 0
          end
        end
      end

      #
      # Give up the turn while the block runs (waiting for typed
      # input), and take it back after. Does nothing extra if this
      # thread doesn't have the turn.
      #
      def give_up
        return yield unless mine?

        depth = @depth
        released = false
        begin
          # Ctrl-C mustn't land halfway through giving it up, or through
          # taking it back: the run that gave it up still holds it, as
          # far as it knows. A Ctrl-C before the release leaves the turn
          # as it was.
          Thread.handle_interrupt( Object => :never ) do
            @owner = nil
            @depth = 0
            @lock.unlock
            released = true
          end
          return yield
        ensure
          Thread.handle_interrupt( Object => :never ) do
            @lock.lock if released
            @owner = Thread.current
            @depth = depth
          end
        end
      end

      #
      # Does this thread have the turn?
      #
      def mine?
        return @owner == Thread.current
      end

      #
      # Does anyone have the turn?
      #
      def taken?
        return !@owner.nil?
      end


      # ---------------------------------------------------------------------
      #    Queued work
      # ---------------------------------------------------------------------

      #
      # Queue work to run in its turn. Safe from any thread. With a
      # key, work with the same key already waiting means this isn't
      # added. True if it was added.
      #
      def add( key = nil, &work )
        @queue_lock.synchronize do
          return false if key && @queue.any? { |k, _| k == key }

          @queue << [ key, work ]
          return true
        end
      end

      #
      # Is any work waiting?
      #
      def queued?
        return @queue_lock.synchronize { !@queue.empty? }
      end

      #
      # How many pieces of work are waiting?
      #
      def queued_count
        return @queue_lock.synchronize { @queue.size }
      end

      #
      # Run the work that was waiting when this started, in order, each
      # in its turn. Work queued while it runs waits for the next call,
      # so slow work that comes due again can't keep the prompt from
      # reading what's typed. Returns how many ran.
      #
      def run_queued
        count = 0
        queued_count.times do
          item = next_item
          break unless item

          take { item.last.call }
          count += 1
        end
        return count
      end

      #
      # Drop everything that's waiting (quitting).
      #
      def clear_queue
        @queue_lock.synchronize { @queue.clear }
      end


      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # A run inside this thread's turn: count the depth so the turn
      # isn't let go of until the outermost run ends.
      #
      def nested
        @depth += 1
        begin
          return yield
        ensure
          @depth -= 1
        end
      end

      #
      # Take the next piece of work off the queue, or nil.
      #
      def next_item
        return @queue_lock.synchronize { @queue.shift }
      end

    end
  end
end
