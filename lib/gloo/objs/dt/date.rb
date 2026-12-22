# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2020 Eric Crane.  All rights reserved.
#
# A Date object (does not include a time).
#
require_relative '../basic/formatting'

module Gloo
  module Objs
    class Date < Gloo::Core::Obj

      include Formatting

      KEYWORD = 'date'.freeze
      KEYWORD_SHORT = 'date'.freeze
      # What format uses when it's given none.
      FORMAT_SAMPLE = '%Y-%m-%d'.freeze
      DEFAULT_FORMAT = '%Y.%m.%d'.freeze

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
        # Worked out first and set once, so the change is announced with
        # the text it ends as.
        v = new_value
        v = @engine.converter.convert( new_value, 'Date', nil ) unless DtTools.is_dt_type? v
        v = v.strftime( DEFAULT_FORMAT ) if DtTools.is_dt_type? v
        self.value = v
      end

      #
      # Value for a SQL query.
      #
      def sql_value
        return nil if self.value.blank?
        
        return Chronic.parse( self.value )
      end

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + %w[now add sub mm dd yy yyyy format]
      end

      #
      # Set to the current date.
      #
      def msg_now
        self.set_value( DateTime.now )
        @engine.heap.it.set_to self.value
      end

      #
      # Add the given modifier to the date.
      #
      def msg_add
        data = nil
        if @params&.token_count&.positive?
          data, ok = params_value
          return false unless ok
        end
        modifier = DtTools.amount( @engine, data )
        return false unless modifier
        
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        new_value = DtTools.add( dt, modifier )
        self.set_value( new_value )
        @engine.heap.it.set_to self.value
      end

      #
      # Subtract the given modifier from the date.
      #
      def msg_sub
        data = nil
        if @params&.token_count&.positive?
          data, ok = params_value
          return false unless ok
        end
        modifier = DtTools.amount( @engine, data )
        return false unless modifier

        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        self.set_value( DtTools.sub( dt, modifier ) )
        @engine.heap.it.set_to self.value
      end

      #
      # Get the month.
      #
      def msg_mm
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to "#{dt.month}".rjust(2, '0')
      end

      #
      # Get the day.
      #
      def msg_dd
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to "#{dt.day}".rjust(2, '0')
      end

      #
      # Get the year.
      #
      def msg_yyyy
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to dt.year.to_s
      end

      #
      # Get the year (2 digit).
      #
      def msg_yy
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to dt.year.to_s[-2..-1]
      end

      # 
      # Format the date.
      #
      # @param format [String] The format to use.
      #
      def msg_format
        fmt = FORMAT_SAMPLE
        if @params&.token_count&.positive?
          data, ok = params_value
          return false unless ok
          fmt = data
        end
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        put_formatted( fmt, FORMAT_SAMPLE ) { dt.strftime( fmt ) }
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
          :description => 'A reference to a date, but without time. The ' \
            "default format is: #{DEFAULT_FORMAT}. Note that you can " \
            'put a date into a datetime object. You can also put a ' \
            'Chronic phrase into the date.',
          :messages => [
            'now — Set to the current system date.',
            'add {amount} — Add the amount to the date: a number and a unit, such as "90 minutes" or "3 months". Units: second, minute, hour, day, week, fortnight, month, year (singular or plural). A number with no unit is days, with a warning. Changes the value, and puts the new value in it.',
            'sub {amount} — Subtract the amount from the date, written as for add. Changes the value, and puts the new value in it.',
            'dd — Get the day portion of the date. Put the day number into it.',
            'mm — Get the month portion of the date. Put the month number into it.',
            'yy — Get the 2 digit year portion of the date. Put the 2 digit year into it.',
            'yyyy — Get the 4 digit year portion of the date. Put the 4 digit year into it.',
            'format {fmt} — Format the date using a strftime-style format string. Default if none given: %Y-%m-%d. It will have the formatted string.'
          ],
          :errors => [
            "Could not format {path}: '{fmt}' is not a format like '%Y-%m-%d'. — The format can't be used. The value is left as it is; it is false."
          ],
          :notes => 'A value that isn\'t a date (eg. \'2026-02-31\') is left with no value, with a warning: "\'2026-02-31\' is not a date; using no value."',
          :examples => <<~EXAMPLES.strip
            #
            # Show the current date.
            #

            date [can] :
              d [date] :
              on_load [script] :
                tell date.d to now
                show date.d
              next [script] :
                put 'tomorrow' into date.d
                show date.d
          EXAMPLES
        }
      end

    end
  end
end
