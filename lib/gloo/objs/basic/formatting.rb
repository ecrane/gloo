# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What the format message shares, in the numbers ([int], [decimal]) and
# the dates ([date], [time], [datetime]): a format Ruby can't use is an
# error that says so, and it is false; and commas in a number.
#

module Gloo
  module Objs
    module Formatting

      NUMBER_SAMPLE = '%05d'.freeze
      DECIMAL_SAMPLE = '%.2f'.freeze
      BAD_FORMAT_ERR = "Could not format %s: '%s' is not a format like '%s'.".freeze
      NO_PLACE_WARN = "%s: the format '%s' has no place for the value.".freeze

      # What Ruby raises for a format it can't use.
      BAD_FORMAT_EXCEPTIONS = [ ArgumentError, TypeError, RangeError ].freeze

      #
      # Run the block, which formats the value with fmt, and put the
      # result in it. If Ruby can't use the format, that's an error, and
      # it is false. sample is a format that would work.
      #
      def put_formatted( fmt, sample )
        @engine.heap.it.set_to yield
      rescue *BAD_FORMAT_EXCEPTIONS
        @engine.err format( BAD_FORMAT_ERR, pn, fmt, sample )
        @engine.heap.it.set_to false
        return false
      end

      #
      # Format a number with a sprintf-style format, and put the result in
      # it. A format with no place for the number (no %) is used as it
      # is, with a warning.
      #
      def put_formatted_number( fmt, sample )
        put_formatted( fmt, sample ) do
          formatted = yield
          # %% is a percent sign, not a place for the value.
          has_place = fmt.gsub( '%%', '' ).include?( '%' )
          @engine.warn format( NO_PLACE_WARN, pn, fmt ) unless has_place
          formatted
        end
      end

      #
      # Put commas in a whole number's text, by thousands; a minus sign
      # isn't a digit (-100 has none).
      #
      def with_commas( text )
        return text.gsub( /(\d)(?=(\d{3})+\z)/, '\1,' )
      end

    end
  end
end
