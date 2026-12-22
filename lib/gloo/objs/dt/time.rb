# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2020 Eric Crane.  All rights reserved.
#
# A Time object (does not include a date).
#
require_relative '../basic/formatting'

module Gloo
  module Objs
    class Time < Gloo::Core::Obj

      include Formatting

      KEYWORD = 'time'.freeze
      KEYWORD_SHORT = 'time'.freeze
      # What format uses when it's given none.
      FORMAT_SAMPLE = '%H:%M:%S'.freeze
      DEFAULT_FORMAT = '%I:%M:%S %P'.freeze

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
        v = @engine.converter.convert( new_value, 'Time', nil ) unless DtTools.is_dt_type? v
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
        return super + %w[now add sub hh mm ss am format]
      end

      #
      # Set to the current time.
      #
      def msg_now
        self.set_value( DateTime.now )
        @engine.heap.it.set_to self.value
      end

      #
      # Add the given modifier to the time.
      #
      def msg_add
        data = nil
        if @params&.token_count&.positive?
          data, ok = params_value
          return false unless ok
        end
        modifier = DtTools.amount( @engine, data, 'hour' )
        return false unless modifier
        
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        new_value = DtTools.add( dt, modifier )
        self.set_value( new_value )
        @engine.heap.it.set_to self.value
      end

      #
      # Subtract the given modifier from the time.
      #
      def msg_sub
        data = nil
        if @params&.token_count&.positive?
          data, ok = params_value
          return false unless ok
        end
        modifier = DtTools.amount( @engine, data, 'hour' )
        return false unless modifier

        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        self.set_value( DtTools.sub( dt, modifier ) )
        @engine.heap.it.set_to self.value
      end

      #
      # Get the hour.
      #
      def msg_hh
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to "#{dt.hour}".rjust(2, '0')
      end

      #
      # Get the minute.
      #
      def msg_mm
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to "#{dt.min}".rjust(2, '0')
      end

      #
      # Get the second.
      #
      def msg_ss
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to "#{dt.sec}".rjust(2, '0')
      end

      #
      # Get the AM/PM.
      #
      def msg_am
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        @engine.heap.it.set_to dt.strftime( '%p' )
      end

      #
      # Format the time.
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
          :description => 'A reference to a time, but without a date. ' \
            "The default format is: #{DEFAULT_FORMAT}. Note that you " \
            'can put a time into a datetime object. You can also put a ' \
            'Chronic phrase into the time.',
          :messages => [
            'now — Set to the current system time.',
            'add {amount} — Add the amount to the time: a number and a unit, such as "90 minutes" or "3 months". Units: second, minute, hour, day, week, fortnight, month, year (singular or plural). A number with no unit is hours, with a warning. Changes the value, and puts the new value in it.',
            'sub {amount} — Subtract the amount from the time, written as for add. Changes the value, and puts the new value in it.',
            'hh — Get the hour portion of the time. Put the hour into it.',
            'mm — Get the minute portion of the time. Put the minute into it.',
            'ss — Get the second portion of the time. Put the second into it.',
            'am — Get the am/pm portion of the time. Put "am" or "pm" into it.',
            'format {fmt} — Format the time using a strftime-style format string. Default if none given: %H:%M:%S. It will have the formatted string.'
          ],
          :errors => [
            "Could not format {path}: '{fmt}' is not a format like '%H:%M:%S'. — The format can't be used. The value is left as it is; it is false."
          ],
          :notes => 'A value that isn\'t a time is left with no value, with a warning. A clock time out of range (eg. \'25:99\') is used as a best guess, with a warning that shows the time used.',
          :examples => <<~EXAMPLES.strip
            #
            # Show the current time.
            #

            time [can] :
              t [time] :
              on_load [script] :
                tell time.t to now
                show time.t
              next [script] :
                put '1 hour from now' into time.t
                show time.t
          EXAMPLES
        }
      end

    end
  end
end
