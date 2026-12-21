# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# Show a single object's value.
#

module Gloo
  module Verbs
    class Show < Gloo::Core::Verb

      KEYWORD = 'show'.freeze
      KEYWORD_SHORT = 'print'.freeze
      IN = 'in'.freeze
      NOT_A_COLOR_ERR = "Could not show in color: '%s' is not a color.".freeze
      MISSING_COLOR_ERR = 'Missing color after in.'.freeze

      #
      # Run the verb.
      #
      def run
        if @tokens.token_count > 1
          # The color, if any, follows the last in: show 'Done' in green.
          value, color = split_at_last_word( @tokens.params, IN )
          value = drop_dangling_word( value, IN, MISSING_COLOR_ERR ) unless color

          # A failed expression is still shown as far as it got (a best
          # guess, and handy when debugging), but it is false.
          result, ok = evaluate_expr( value )
          @engine.log.show get_formatted_string( result, color )
          @engine.heap.it.set_to( ok ? result : false )
        else
          @engine.log.show ''
        end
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
      # Get the formatted string: in the color given after in, if any.
      # A color that can't be worked out (already reported), or that
      # isn't a color (reported here), shows the string plain.
      #
      def get_formatted_string( str, color_tokens )
        return str unless color_tokens

        val, ok = evaluate_expr( color_tokens )
        return str unless ok && val

        color = val.to_s.strip.downcase
        unless @engine.platform.color?( color )
          @engine.err format( NOT_A_COLOR_ERR, val )
          return str
        end

        return @engine.platform.get_colorized_string( str, color.to_sym )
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
          :description => "Show an object's value, a literal or the " \
            'result of an evaluation.',
          :syntax => [
            'show',
            'show {target}',
            'show {target} in {color}'
          ],
          :parameters => [
            '{target} — The object that we want to see. The target ' \
              'might be the path to an object, a literal or an ' \
              'expression to be evaluated before being shown. With no ' \
              'target, show shows a blank line.',
            '{color} — Optional color for the text, after in: a color ' \
              'name such as green, or an object holding one. A color ' \
              'that can\'t be worked out, or isn\'t a color, is ' \
              'reported and the text is shown plain. in is the color ' \
              'only as a word on its own, outside quotes and groups.'
          ],
          :result => "The object's value is shown, or the literal, or " \
            'the result of the evaluated expression is shown. It will ' \
            "contain the object's value. If the expression fails (eg. " \
            'it names a missing object), the error is reported and ' \
            'what was worked out so far is still shown, but it is false.',
          :errors => [
            "#{MISSING_COLOR_ERR} — in was written with no color after " \
              'it (syntax error). The text is still shown, plain.',
            "#{format( NOT_A_COLOR_ERR, '{color}' )} — The color is " \
              'not a color name. The text is still shown, plain.'
          ],
          :examples => <<~EXAMPLES.strip,
            > show "me"
            > show "hello " "world"
            > show 132 * 23
            > show 'total: ' ( 2 + 3 )
            > show 'Done' in green

            > create x : "boo"
            > show x
          EXAMPLES
          :notes => <<~NOTES.strip
            Example with Color:

            #
            # Show multiple messages in color
            #

            colors [can] :
              var [string] : red
              on_load [script] :
                show "red" in colors.var
                show "blue" in blue
                show "green" in green
                show "white" in white
                show "black" in black
                show "yellow" in yellow
          NOTES
        }
      end

    end
  end
end
