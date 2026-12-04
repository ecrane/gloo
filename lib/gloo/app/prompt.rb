# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2024 Eric Crane.  All rights reserved.
#
# CLI input.
#
require 'active_support'
require 'colorize'
require 'colorized_string'
require 'inquirer'
require "reline"

module Gloo
  module App
    class Prompt

      # The engine's turns (see Gloo::Exec::Turns), given up while
      # waiting for typed input. Nil when there's no engine.
      attr_accessor :turns

      # Runs the queued work (Engine#run_queued) while waiting at the
      # prompt. Nil when there's no engine.
      attr_accessor :on_idle

      class << self
        # The prompt waiting for a line now, if any (see RelineHook).
        attr_accessor :waiting
      end

      #
      # Set up Prompt.
      #
      # Set up Prompt with the given platform.
      def initialize platform
        @platform = platform
      end

      #
      # Raised by the Reline hook to leave the prompt when work is
      # queued (a timer tick). Not a StandardError, so nothing between
      # the hook and ask catches it.
      #
      class WorkDue < Exception; end

      #
      # Show the prompt and get input.
      # Use the default prompt if none is provided.
      #
      # Work that comes due while waiting (a timer tick) runs where the
      # prompt was, and then the prompt is shown again below its output
      # with what was typed, so the work can use a prompt of its own.
      #
      def ask( prompt = nil, default_value = nil )
        prompt ||= default_prompt
        return read_line( "#{prompt} ", default_value )
      end

      #
      # Read a line at a prompt shown exactly as given (ask adds a
      # space): for a core library's own prompt, like gloo-cli's
      # [shell]. As with ask, work that comes due while waiting runs,
      # and the prompt comes back with what was typed. Nil at the end of
      # input; Ctrl-C raises Interrupt.
      #
      def read_line( prompt_text, default_value = nil )
        typed = default_value
        point = nil

        loop do
          begin
            return read_once( prompt_text, typed, point )
          rescue WorkDue
            typed = Reline.line_buffer.to_s
            point = Reline.point
            run_work
          end
        end
      end

      #
      # Called by the Reline hook every 10ms while waiting for a line:
      # if work is queued, clear the prompt and leave it, so ask can run
      # the work. Not while work run from a prompt is still running.
      #
      def leave_for_work( editor )
        return if @running_work || @on_idle.nil? || !@turns&.queued?

        RelineHook.clear_prompt( editor )
        raise WorkDue
      end

      #
      # What had been typed at the prompt when it was last left: after
      # Ctrl-C, empty if nothing had been typed.
      #
      def line_typed
        return Reline.line_buffer.to_s
      end

      # 
      # Prompt for multiline input.
      # 
      def multiline( prompt )
        puts 'To end input, type a period on a line by itself.'
        text = waiting_for_input do
          Reline.readmultiline( "#{prompt} ", true ) do |input|
            input.split.last == '.'
          end
        end
    
        return text.lines[0..-2]
      end

      # 
      # Confirmation prompt.
      # Answer is yes or no.
      # 
      def yes?( prompt )
        value = waiting_for_input { Ask.confirm "#{prompt} " }
        return value
      end

      # 
      # Show a selection list to choose from.
      # 
      def select( prompt, options )
        i = waiting_for_input { Ask.list prompt, options }
        return options[ i ]
      end

      # ---------------------------------------------------------------------
      #    Private Functions
      # ---------------------------------------------------------------------

      private

      #
      # Read a line, starting with the text given (what was typed
      # before the prompt was left for work) and the cursor where it was.
      #
      def read_once( prompt_text, typed, point )
        unless typed.to_s.empty?
          Reline.pre_input_hook = proc do
            Reline.insert_text( typed )
            Reline.point = point if point
          end
        end
        return reading_line { Reline.readline( prompt_text, true ) }
      ensure
        Reline.pre_input_hook = nil
      end

      #
      # Run the queued work, its output where the prompt was. A prompt
      # inside the work doesn't leave for more work until it's done.
      #
      def run_work
        @running_work = true
        @on_idle.call
        RelineHook.finish_line
      ensure
        @running_work = false
      end

      #
      # Wait for a line typed at a Reline prompt: give up the turn, and
      # leave for queued work while waiting (see RelineHook).
      #
      def reading_line( &block )
        outer = Prompt.waiting
        Prompt.waiting = self
        return waiting_for_input( &block )
      ensure
        Prompt.waiting = outer
      end

      #
      # Wait for typed input: give up the turn while waiting, so
      # another script can run (see Gloo::Exec::Turns).
      #
      def waiting_for_input( &block )
        return yield unless @turns

        return @turns.give_up( &block )
      end

      #
      # Get the default prompt text.
      #
      def default_prompt
        dt = DateTime.now
        d = dt.strftime( '%Y.%m.%d' )
        t = dt.strftime( '%I:%M:%S' )
        theme = @platform.theme
        return "#{theme.heading( 'gloo' )} #{theme.accent( d )} #{theme.emphasis( t )} >"
      end

    end
  end
end
