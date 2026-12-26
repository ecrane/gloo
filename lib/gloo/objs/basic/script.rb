# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# A Script.
# A set of commands to be run.
#

module Gloo
  module Objs
    class Script < Gloo::Core::Obj

      KEYWORD = 'script'.freeze
      KEYWORD_SHORT = 'cmd'.freeze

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
      # Set the value with any necessary type conversions.
      #
      def set_value( new_value )
        self.value = new_value.to_s
      end

      #
      # Set the value as an array.
      #
      def set_array_value( arr )
        self.value = arr
        @line_numbers = []
      end

      #
      # Add a line (cmd) to the script. number is the line it's on in the
      # script's body as written, counting comments and blank lines; the
      # next one if it isn't given.
      #
      def add_line( line, number = nil )
        if self.value_string?
          first = self.value
          self.set_array_value []
          keep_line( first, 1 ) unless first.strip.empty?
        elsif self.value_is_blank?
          self.set_array_value []
        end
        keep_line( line.strip, number || ( line_number( line_count - 1 ) + 1 ) )
      end

      #
      # The line a command is on in the script's body as written, given
      # its position in the value (from 0): comments and blank lines
      # count. Without that (a value made by a script), its place among
      # the commands.
      #
      def line_number( index )
        known = value_is_array? && @line_numbers&.size == value.size
        return ( known && index >= 0 ? @line_numbers[ index ] : nil ) || ( index + 1 )
      end

      #
      # A copy of a script knows its lines' numbers too.
      #
      def take_state( source )
        super
        @line_numbers = source.line_numbers.dup
      end

      # The line each command is on (see line_number).
      attr_reader :line_numbers
      protected :line_numbers

      #
      # Does this object support multi-line values?
      # Initially only true for scripts.
      #
      def multiline_value?
        return true
      end

      #
      # Get the number of lines in this script.
      #
      def line_count
        return self.value.count if self.value_is_array?

        if self.value_string?
          return self.value.strip.empty? ? 0 : 1
        end

        return 0
      end

      #
      # Add a command to the value, and note its line.
      #
      def keep_line( line, number )
        @line_numbers ||= []
        self.value << line
        @line_numbers << number
      end
      private :keep_line

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + [ 'run' ]
      end

      #
      # Send the object the unload message.
      #
      def msg_run
        s = Gloo::Exec::Script.new( @engine, self )
        s.run
        @broke_loop = s.broke_loop?
        @returned = s.returned?
      end

      #
      # Did a return with a value end this script's last run? Its answer
      # is then in it, so what ran it can tell an answer from whatever
      # its lines left there.
      #
      def returned?
        return @returned == true
      end

      #
      # Did a break loop end this script's last run? A loop uses this
      # to stop when its do script says break loop.
      #
      def broke_loop?
        return @broke_loop == true
      end

      # ---------------------------------------------------------------------
      #    Object Documentation
      # ---------------------------------------------------------------------

      #
      # Get the object's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'An executable script — a set of commands to ' \
            'be run. A single command can go on the same line, after the ' \
            ':, as in done [script] : eval x > 100; more go on the lines ' \
            'below. A command line may end with an inline `# ...` ' \
            'comment; it is ignored when the line runs but kept when ' \
            'the file is saved.',
          :messages => [
            'run — Run the script. The script can be run by telling the ' \
              'object to run, or via the run verb. A script can answer ' \
              'with return, which puts a value in it and ends the script.'
          ],
          :examples => <<~EXAMPLES.strip
            script [can] :
              on_load [script] :
                show "Showing multiple lines..."
                show script.msg1
                show script.msg2
                show script.msg3
                show "Done."
              msg1 [string] : one
              msg2 [string] : two
              msg3 [string] : three
          EXAMPLES
        }
      end

    end
  end
end
