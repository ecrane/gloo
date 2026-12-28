# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo help: the list of commands, or everything about one, with the raw
# commands it stands for.
#

module Goo
  module Commands
    class Help < Goo::Command

      VERB = 'help'.freeze
      SUMMARY = "List the commands, or show one command's help.".freeze
      USAGE = [ 'goo help', 'goo help {command}' ].freeze

      #
      # Show the list, or the help for the command named.
      #
      def run( words, _options )
        return show_list if words.empty?

        verb, *extra = words
        no_more_words( extra )
        show_command( Runner.command_named( verb ) )
      end


      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # Show every command, a line each.
      #
      def show_list
        @out.title 'goo, the developer tool for gloo'
        @out.show
        @out.rows( Runner::COMMANDS.map { |c| [ c::VERB, c::SUMMARY ] } )
        @out.show
        @out.show "For more about one: goo help {command}"
      end

      #
      # Show everything about a command.
      #
      def show_command( command )
        @out.title "goo #{command::VERB}"
        @out.show "  #{command::SUMMARY}"
        section 'Usage', command::USAGE
        @out.show "\n#{command::DETAILS}" if command::DETAILS
        unless command::OPTIONS.empty?
          @out.show
          @out.title 'Options'
          @out.rows( command::OPTIONS )
        end
        section 'Without goo', command::EQUIVALENT
      end

      #
      # Show a heading and its lines, if there are any.
      #
      def section( heading, lines )
        return if lines.empty?

        @out.show
        @out.title heading
        lines.each { |line| @out.show "  #{line}" }
      end

    end
  end
end
