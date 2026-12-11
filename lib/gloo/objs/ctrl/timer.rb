# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A timer: run a script once after a while, or every so often.
#
#   tea [timer] :
#     after [string] : 4 minutes
#     on_tick [script] :
#       show 'Tea is ready'
#
# on_tick runs about when it's due, never in the middle of another
# script, and never piled up: ticks missed while something else ran
# become one. Timers run on the engine's clock (see
# Gloo::Exec::Clock). A timer that leaves the heap (unloaded, reloaded,
# or deleted) stops; one that's moved keeps running.
#

module Gloo
  module Objs
    class Timer < Gloo::Core::Obj

      KEYWORD = 'timer'.freeze
      KEYWORD_SHORT = 'timer'.freeze
      AFTER = 'after'.freeze
      EVERY = 'every'.freeze
      ON_TICK = 'on_tick'.freeze

      # The unit for a number with no unit.
      DEFAULT_UNIT = 'second'.freeze

      ALREADY_RUNNING_WARN = "Timer '%s' is already running.".freeze
      NOT_RUNNING_WARN = "Timer '%s' isn't running.".freeze
      START_ERR = "Could not start timer '%s': %s.".freeze
      NO_INTERVAL = 'it has no after or every'.freeze
      BOTH_INTERVALS = 'it has both after and every'.freeze
      NO_ON_TICK = 'it has no on_tick script'.freeze
      NOT_POSITIVE = "the interval '%s' must be more than 0 seconds".freeze

      #
      # The name of the object type.
      #
      def self.typename
        return KEYWORD
      end

      #
      # The short name of the object type.
      #
      def self.short_typename
        return KEYWORD_SHORT
      end

      #
      # Is the timer running (counting down, or waiting to tick)?
      #
      def running?
        return clock.scheduled?( self )
      end

      #
      # The clock the timer runs on: the engine's.
      #
      def clock
        return @engine.clock
      end

      #
      # The timer is leaving the heap: it stops, so nothing is left on
      # the clock that can't be named.
      #
      def leaving_heap
        clock.cancel( self )
        super
      end

      # ---------------------------------------------------------------------
      #    Children
      # ---------------------------------------------------------------------

      #
      # Does this object have children to add when an object
      # is created in interactive mode?
      # This does not apply during obj load, etc.
      #
      def add_children_on_create?
        return true
      end

      #
      # Add children to this object.
      # This is used by containers to add children needed
      # for default configurations.
      #
      def add_default_children
        fac = @engine.factory
        fac.create_string EVERY, '', self
        fac.create_script ON_TICK, '', self
      end

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + %w[start stop restart running?]
      end

      #
      # Start the timer. If it's already running, warn and change
      # nothing (restart starts the count again).
      #
      def msg_start
        return @engine.warn( format( ALREADY_RUNNING_WARN, name ) ) if running?

        start
      end

      #
      # Stop the timer. Warn if it isn't running.
      #
      def msg_stop
        return @engine.warn( format( NOT_RUNNING_WARN, name ) ) unless running?

        clock.cancel( self )
      end

      #
      # Start the count again from now, whether or not it was running.
      #
      def msg_restart
        clock.cancel( self )
        start
      end

      #
      # Is the timer running? The answer goes in it.
      #
      def msg_running?
        @engine.heap.it.set_to running?
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Put the timer on the clock: once (after) or repeating (every).
      # If it can't start, report why and put false into it.
      #
      def start
        repeat, seconds = interval
        return start_err( NO_ON_TICK ) if seconds && !find_child( ON_TICK )
        return unless seconds

        if repeat
          clock.every( self, seconds ) { tick }
        else
          clock.after( self, seconds ) { tick }
        end
      end

      #
      # Run on_tick (in its turn: see Gloo::Exec::Clock).
      #
      def tick
        o = find_child ON_TICK
        Gloo::Exec::Dispatch.message( @engine, 'run', o ) if o
      end

      #
      # Whether the timer repeats, and its interval in seconds:
      # [ repeat, seconds ]. Seconds is nil, with the reason reported,
      # if there's no good interval.
      #
      def interval
        # An alias (every [alias] : ROTATE_SECONDS) gives its target.
        after = find_child_resolve_alias( AFTER )
        every = find_child_resolve_alias( EVERY )
        after = nil if blank_value?( after )
        every = nil if blank_value?( every )

        return [ false, start_err( BOTH_INTERVALS ) ] if after && every
        return [ false, start_err( NO_INTERVAL ) ] unless after || every

        o = after || every
        return [ !every.nil?, seconds_in( o.value ) ]
      end

      #
      # Is the child's value missing or blank?
      #
      def blank_value?( obj )
        return true if obj.nil?

        return obj.value.to_s.strip.empty?
      end

      #
      # The interval in seconds. A number is seconds; text is a whole
      # number and a unit, as datetime's add takes it ("10 minutes").
      # Nil, with the reason reported, if it isn't one.
      #
      def seconds_in( value )
        seconds = number_of_seconds( value )
        # Not an interval: DtTools has reported it and put false in it.
        return nil if seconds.nil?
        return start_err( format( NOT_POSITIVE, value.to_s.strip ) ) unless seconds.positive?

        return seconds
      end

      #
      # The value as seconds: a number, or text such as "4 minutes".
      # Nil if it's neither (already reported for text).
      #
      def number_of_seconds( value )
        return value if value.is_a?( Numeric )

        text = value.to_s.strip
        return text.to_f if text.match?( /\A-?\d+(\.\d+)?\z/ )

        amount = DtTools.amount( @engine, text, DEFAULT_UNIT )
        return nil unless amount

        count, unit = amount.split( ' ' )
        return count.to_i.send( unit.downcase ).to_f
      end

      #
      # Report why the timer can't start, and put false into it.
      # Returns nil.
      #
      def start_err( why )
        @engine.err format( START_ERR, name, why )
        @engine.heap.it.set_to false
        return nil
      end

      # ---------------------------------------------------------------------
      #    Object Documentation
      # ---------------------------------------------------------------------

      public

      #
      # Get the object's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'Run a script once after a while (after), or every so often (every). ' \
            "on_tick runs about when it's due, never in the middle of another script: a tick " \
            'that comes due while a script runs waits for it to end, and ticks missed meanwhile ' \
            'become one. At the gloo prompt, or while a script waits at a prompt, the output ' \
            'appears above the prompt, and what was typed is kept.',
          :children => [
            'after (string) — Go off once, this long after start, then stop. ' \
              "A number is seconds ('30'); text is a whole number and a unit: " \
              'second, minute, hour, day, week, fortnight, month or year (4 minutes, 2 hours).',
            'every (string) — Go off every so often, until stopped. The same forms as after. ' \
              'The next tick is due this long after the last one ran. Give after or every, not both.',
            'on_tick (script) — Run each time the timer goes off.'
          ],
          :messages => [
            'start — Start the timer. If it is already running, warns and changes nothing (use restart).',
            "stop — Stop the timer. If it isn't running, warns.",
            'restart — Start the count again from now, whether or not the timer was running.',
            'running? — Is the timer running? An after timer stops once it has gone off.'
          ],
          :result => 'running? puts true or false in it. start, stop and restart leave it alone, ' \
            "unless the timer can't start (false).",
          :errors => [
            "#{format( START_ERR, '{name}', NO_INTERVAL )} — Give after or every. The timer doesn't start; it is false.",
            "#{format( START_ERR, '{name}', BOTH_INTERVALS )} — Give one: after goes off once, every repeats. it is false.",
            "#{format( START_ERR, '{name}', NO_ON_TICK )} — There is nothing to run. it is false.",
            "#{format( START_ERR, '{name}', format( NOT_POSITIVE, '{interval}' ) )} — it is false.",
            "'{interval}' is not an amount like '1 day' or '3 months'. — The interval isn't a number or a whole number and a unit (no fractions: 90 minutes, not 1.5 hours). it is false.",
            "Warning: #{format( ALREADY_RUNNING_WARN, '{name}' )} — start on a running timer changes nothing; restart starts the count again.",
            "Warning: #{format( NOT_RUNNING_WARN, '{name}' )} — stop on a timer that isn't running."
          ],
          :examples => <<~EXAMPLES.strip,
            tea [timer] :
              after [string] : 4 minutes
              on_tick [script] :
                show 'Tea is ready'

            refresh [timer] :
              every [string] : 10 minutes
              on_tick [script] :
                tell data to reload

            tell tea to start
            check tea for running?
          EXAMPLES
          :notes => 'A timer only goes off while gloo keeps running: at the gloo prompt, in an app, ' \
            'or in a script run while a timer is running (gloo waits for the timers, and quits ' \
            'when none is left). A timer that leaves the heap (unloaded, reloaded, or deleted ' \
            'with its container\'s children) stops; one that\'s moved keeps running. ' \
            'See Application, Timers.'
        }
      end

    end
  end
end
