# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Leave the prompt when work is queued (a timer tick), so the work
# runs and its output appears where the prompt was. Prompt#ask then
# shows the prompt again below it, with what was typed.
#
# Reline's wait for a key polls every 10ms and calls
# LineEditor#handle_signal each time, on the main thread. The hook
# checks the queue there, and leaves the prompt the way Ctrl-C does:
# by raising out of it.
#
# This uses Reline internals (handle_signal, @rendered_screen): the
# gemspec pins Reline, and test/app/reline_hook_test.rb fails if they
# change.
#
require 'reline'

module Gloo
  module App
    module RelineHook

      # Clear from the cursor to the end of the screen.
      CLEAR_BELOW = "\e[J".freeze

      #
      # Handle signals as Reline does, then leave the prompt that's
      # waiting if work is queued.
      #
      def handle_signal
        super
        Gloo::App::Prompt.waiting&.leave_for_work( self )
      end

      #
      # Clear the prompt and what was typed, so the work's output goes
      # where it was. Only at a terminal.
      #
      def self.clear_prompt( editor )
        return unless editor && terminal?

        screen = editor.instance_variable_get( :@rendered_screen )
        Reline::IOGate.move_cursor_up( screen.cursor_y ) if screen.cursor_y.positive?
        Reline::IOGate.move_cursor_column( 0 )
        $stdout.write CLEAR_BELOW
        $stdout.flush
      end

      #
      # After the work: if its output didn't end its line, end it, so
      # the prompt starts on a line of its own. Only at a terminal.
      #
      def self.finish_line
        return unless terminal?

        $stdout.flush
        $stdout.write "\r\n" if Reline::IOGate.cursor_pos.x.positive?
        $stdout.flush
      end

      #
      # Is the prompt on a terminal that can be cleared?
      #
      def self.terminal?
        return $stdout.tty? && Reline::IOGate.respond_to?( :cursor_pos )
      end

    end
  end
end

Reline::LineEditor.prepend( Gloo::App::RelineHook )
