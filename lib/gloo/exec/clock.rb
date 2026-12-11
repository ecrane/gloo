# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The interpreter's clock: runs work after so many seconds, or every so
# many seconds ([timer] uses it).
#
# The clock never runs gloo itself. When work comes due, it's queued in
# the engine's turns (see Gloo::Exec::Turns), and the main thread runs
# it when nothing else is running: at the prompt, while a script waits
# at a prompt, or after the command that was running.
#
# Repeating work is due again so many seconds after it last ran, not
# after it last came due. While it waits its turn it isn't due again,
# so ticks missed while something else ran become one.
#
# A background thread checks what's due. A test can make a clock with
# no thread and a time it sets, and call check itself.
#

module Gloo
  module Exec
    class Clock

      # How long the thread sleeps at most between checks, in seconds.
      MAX_SLEEP = 0.25

      # How long it sleeps at least, so it never spins.
      MIN_SLEEP = 0.01

      #
      # Scheduled work: what to run, how often, and when it's next due.
      #
      Entry = Struct.new( :key, :interval, :repeat, :due_at, :work, :queued )

      #
      # Set up a clock that queues work in the given turns. now gives
      # the time in seconds (a test can give its own); with thread
      # false, nothing checks the time but a call to check.
      #
      def initialize( turns, now: nil, thread: true )
        @turns = turns
        @now = now || -> { Process.clock_gettime( Process::CLOCK_MONOTONIC ) }
        @use_thread = thread
        @thread = nil

        @entries = {}
        @lock = Mutex.new
      end


      # ---------------------------------------------------------------------
      #    Scheduling
      # ---------------------------------------------------------------------

      #
      # Run the work once, the given number of seconds from now. Work
      # already scheduled with the same key is replaced.
      #
      def after( key, seconds, &work )
        schedule( key, seconds, false, work )
      end

      #
      # Run the work every given number of seconds, starting that many
      # seconds from now, until cancelled. Work already scheduled with
      # the same key is replaced.
      #
      def every( key, seconds, &work )
        schedule( key, seconds, true, work )
      end

      #
      # Stop the work with the given key from running again (if it's
      # waiting its turn, it doesn't run). True if it was scheduled.
      #
      def cancel( key )
        return @lock.synchronize { !@entries.delete( key ).nil? }
      end

      #
      # Is work with the given key scheduled?
      #
      def scheduled?( key )
        return @lock.synchronize { @entries.key?( key ) }
      end

      #
      # Is any work scheduled?
      #
      def any?
        return @lock.synchronize { !@entries.empty? }
      end

      #
      # Cancel everything (a reset, or quitting).
      #
      def clear
        @lock.synchronize { @entries.clear }
      end

      #
      # Seconds until the next work is due (0 if some is due now), or
      # nil if none is waiting to come due.
      #
      def next_due_in
        @lock.synchronize do
          waiting = @entries.values.reject( &:queued )
          return nil if waiting.empty?

          return [ waiting.map( &:due_at ).min - @now.call, 0 ].max
        end
      end


      # ---------------------------------------------------------------------
      #    Checking the time
      # ---------------------------------------------------------------------

      #
      # Queue the work that's due. Called by the clock's thread, or by
      # a test. Returns how many were queued.
      #
      def check
        due = @lock.synchronize do
          now = @now.call
          @entries.values.select { |e| !e.queued && e.due_at <= now }
        end

        count = 0
        due.each do |entry|
          # Marked queued before it's added: the main thread may run it
          # (and reschedule it, clearing the mark) before add returns.
          @lock.synchronize { entry.queued = true }
          if @turns.add( entry.key ) { run_entry( entry ) }
            count += 1
          else
            # Its key is still waiting from before a restart: try again
            # at the next check.
            @lock.synchronize { entry.queued = false }
          end
        end
        return count
      end

      #
      # Stop the clock's thread (quitting). Scheduled work stays.
      #
      def stop
        @thread&.kill
        @thread = nil
      end


      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Schedule work, replacing any with the same key.
      #
      def schedule( key, seconds, repeat, work )
        @lock.synchronize do
          @entries[ key ] = Entry.new( key, seconds, repeat, @now.call + seconds, work, false )
        end
        start_thread
      end

      #
      # Run work that came due, in its turn. Work cancelled or replaced
      # while it waited doesn't run. Work that runs once is done before
      # it runs (so it can schedule itself again); repeating work is due
      # again the interval after it ran.
      #
      def run_entry( entry )
        return unless current?( entry )

        @lock.synchronize { @entries.delete( entry.key ) } unless entry.repeat
        begin
          entry.work.call
        ensure
          reschedule( entry ) if entry.repeat
        end
      end

      #
      # Repeating work has run: due again the interval from now, unless
      # it was cancelled or replaced meanwhile.
      #
      def reschedule( entry )
        @lock.synchronize do
          next unless @entries[ entry.key ].equal?( entry )

          entry.due_at = @now.call + entry.interval
          entry.queued = false
        end
      end

      #
      # Is this entry still the one scheduled for its key?
      #
      def current?( entry )
        return @lock.synchronize { @entries[ entry.key ].equal?( entry ) }
      end

      #
      # Start the thread that checks the time, if there isn't one.
      #
      def start_thread
        return unless @use_thread
        return if @thread&.alive?

        @thread = Thread.new do
          Thread.current.name = 'gloo clock'
          Kernel.loop do
            check
            sleep( ( next_due_in || MAX_SLEEP ).clamp( MIN_SLEEP, MAX_SLEEP ) )
          end
        end
      end

    end
  end
end
