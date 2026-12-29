# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# A script to be run.
#

module Gloo
  module Exec
    class Script

      attr_accessor :obj

      # Where @. paths in this script start (a Pn). Given its caller's
      # when it's pushed; setting it doesn't change the caller's.
      attr_accessor :context

      #
      # Set up the script.
      #
      def initialize( engine, obj )
        @engine = engine
        @obj = obj
        @break_out = false
        @break_loop = false
        @returned = false
        @line = 0
      end

      #
      # Run the script.
      # The script might be a single string or an array
      # of lines.
      #
      def run
        @engine.exec_env.push_script self
        begin
          run_lines
        rescue Interrupt
          # Ctrl-C between verbs (eg. while a line is parsed): note this
          # script as where it stopped, before it's popped.
          @engine.note_interrupt_location
          raise
        ensure
          # Also when something unwinds the run (runaway recursion).
          @engine.exec_env.pop_script
        end
      end

      #
      # End the script with an answer (return with a value). The answer
      # itself is in it. In a loop's do script, the loop ends too.
      #
      def return_out
        @returned = true
        break_out( loop: loop_do? )
      end

      #
      # Did a return with a value end this script?
      #
      def returned?
        return @returned
      end

      #
      # Is this the do script of a loop (a repeat, an each or an until)?
      #
      def loop_do?
        parent = @obj&.parent
        return false unless parent.is_a?( Gloo::Objs::Repeat ) ||
                            parent.is_a?( Gloo::Objs::Each ) ||
                            parent.is_a?( Gloo::Objs::Until )

        return parent.find_child( Gloo::Objs::Each::DO ).equal?( @obj )
      end

      #
      # The function whose on_invoke this is, or nil.
      #
      def invoked_function
        parent = @obj&.parent
        return nil unless parent.is_a?( Gloo::Objs::Function )

        return parent.find_child( Gloo::Objs::Function::ON_INVOKE ).equal?( @obj ) ? parent : nil
      end

      #
      # Run the script's lines, until the end or a break.
      #
      def run_lines
        if @obj.value.is_a? String
          @line = 1
          @engine.parser.run @obj.value
        elsif @obj.value.is_a? Array
          @obj.value.each_with_index do |line, i|
            break if @break_out

            @line = line_number( i )
            @engine.parser.run line
          end
        end
      end

      #
      # The line in the script's body of the command at a position,
      # counting comments and blank lines ([script] knows them).
      #
      def line_number( index )
        return @obj.respond_to?( :line_number ) ? @obj.line_number( index ) : index + 1
      end

      #
      # Where this script is in its run: its path and the line now
      # running (counting from 1, comments and blank lines too), for
      # error messages.
      #
      def location
        return "#{@obj.pn}, line #{@line}"
      end

      #
      # Generic function to get display value.
      # Can be used for debugging, etc.
      #
      def display_value
        return @obj.pn
      end

      # 
      # Stop running this script. With loop, also end the loop whose
      # do script this is (break loop).
      # 
      def break_out( loop: false )
        @break_out = true
        @break_loop = loop
      end

      #
      # Did a break end this script's run?
      #
      def broke_out?
        return @break_out
      end

      #
      # Did a break loop end this script's run, so its loop should end?
      #
      def broke_loop?
        return @break_loop
      end

    end
  end
end
