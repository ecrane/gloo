# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# End the running script with an answer.
#

module Gloo
  module Verbs
    class Return < Gloo::Core::Verb

      KEYWORD = 'return'.freeze
      KEYWORD_SHORT = 'return'.freeze
      NO_RESULT_ERR = 'Could not return a value from %s: it has no result.'.freeze
      NOT_A_VALUE_ERR = 'Could not return a value from %s: its result is a %s, which holds items, not one value.'.freeze

      #
      # Run the verb.
      # With no value, it's a break. With one, the value goes in it, and
      # from a function's on_invoke into the function's result; the
      # script ends, and a loop whose do script it is. If the value can't
      # be worked out or stored, the script still ends: it was done.
      #
      def run
        script = @engine.exec_env.running_script
        return script&.break_out unless @tokens.params&.any?

        value, ok = work_out_value
        ok &&= store( script&.invoked_function, value )
        @engine.heap.it.set_to( ok ? value : false )
        script&.return_out
      end

      #
      # Get the Verb's keyword.
      #
      def self.keyword
        return KEYWORD
      end

      #
      # Get the Verb's keyword shortcut.
      #
      def self.keyword_shortcut
        return KEYWORD_SHORT
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Work out the value, and say whether that worked (if not, it's
      # been reported).
      #
      def work_out_value
        errors_before = @engine.run_error_count
        value = Gloo::Expr::Expression.new( @engine, @tokens.params ).evaluate
        return value, @engine.run_error_count == errors_before
      end

      #
      # Put the value into the function's result. Nothing to do outside a
      # function. False, with an error, if it can't hold the value.
      #
      def store( function, value )
        return true unless function

        result = function.find_child( Gloo::Objs::Function::RESULT )
        return failed( format( NO_RESULT_ERR, function.pn ) ) unless result

        target = Gloo::Objs::Alias.resolve_alias( @engine, result )
        return failed( format( NO_RESULT_ERR, function.pn ) ) unless target
        if target.is_a?( Gloo::Objs::Container ) || target.appends_children?
          return failed( format( NOT_A_VALUE_ERR, function.pn, target.type_display ) )
        end

        target.set_value( value )
        return true
      end

      #
      # Report why the value couldn't be returned.
      #
      def failed( msg )
        @engine.err msg
        return false
      end

      # ---------------------------------------------------------------------
      #    Verb Documentation
      # ---------------------------------------------------------------------

      #
      # Get the verb's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'End the running script with an answer. In a ' \
            'function, the value goes into its result; in any script, ' \
            'it goes into it.',
          :syntax => [ 'return', 'return {expression}' ],
          :parameters => [
            '{expression} — Optional. The value to return. Without it, ' \
            'return is the same as break.'
          ],
          :result => 'No more lines of the script run, and it has the ' \
            'value. In a function\'s on_invoke, the value is also put ' \
            'into result, and after_invoke still runs. In a loop\'s do ' \
            'script, the whole loop ends, and the script that ran it ' \
            'carries on. If the value can\'t be worked out, the problem ' \
            'is reported, it is false, and the script still ends.',
          :errors => [
            'Could not return a value from {function}: it has no result.',
            'Could not return a value from {function}: its result is a ' \
            '{type}, which holds items, not one value. — A container or ' \
            'an array: fill it in the script instead.'
          ],
          :notes => 'It ends only the script it is in. A script that a ' \
            'function runs is a script of its own, so a return there ' \
            'goes back to the function, with the value in it.',
          :examples => <<~EXAMPLES.strip
            #
            # In a function: shows 0, then 4.
            #
            math [can] :
              divide [ƒ] :
                params [can] :
                  x [int] :
                  y [int] :
                on_invoke [script] :
                  if ^.params.y = 0 then return 0
                  return ^.params.x / ^.params.y
                result [int] :
              on_load [script] :
                show ~>( math.divide 8 0 )
                show ~>( math.divide 8 2 )

            #
            # In a script: shows The order is empty.
            #
            order [can] :
              total [int] : 0
              problem [script] :
                if ^.total = 0 then return 'The order is empty.'
                return ''
              on_load [script] :
                run ^.problem
                show it
          EXAMPLES
        }
      end

    end
  end
end
