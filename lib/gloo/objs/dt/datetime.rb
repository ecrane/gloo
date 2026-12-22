# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2020 Eric Crane.  All rights reserved.
#
# A Date and Time object.
#
require 'active_support/all'
require_relative '../basic/formatting'

module Gloo
  module Objs
    class Datetime < Gloo::Core::Obj

      include Formatting

      KEYWORD = 'datetime'.freeze
      KEYWORD_SHORT = 'dt'.freeze
      # What format uses when it's given none.
      FORMAT_SAMPLE = '%Y-%m-%d %H:%M:%S'.freeze
      DEFAULT_FORMAT = '%Y.%m.%d %I:%M:%S %P'.freeze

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
        v = @engine.converter.convert( new_value, 'DateTime', nil ) unless DtTools.is_dt_type? v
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
        return super + %w[now add sub is_today is_future
          is_past is_yesterday is_tomorrow is_this_week
          begin_day end_day begin_week end_week
          begin_month end_month begin_year end_year format]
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
      # Set the value to the beginning of the month.
      #
      def msg_begin_month
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.beginning_of_month
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      #
      # Set the value to the end of the month.
      #
      def msg_end_month
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.end_of_month
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      #
      # Set the value to the beginning of the year.
      #
      def msg_begin_year
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.beginning_of_year
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      #
      # Set the value to the end of the year.
      #
      def msg_end_year
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.end_of_year
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      #
      # Set the value to the beginning of the week.
      #
      def msg_begin_week
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.beginning_of_week( start_day = :sunday )
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      #
      # Set the value to the end of the week.
      #
      def msg_end_week
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.end_of_week( start_day = :sunday )
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      #
      # Set the value to the beginning of the day.
      #
      def msg_begin_day
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.beginning_of_day
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      # 
      # Set the value to the end of the day.
      # 
      def msg_end_day
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        dt = dt.to_time.end_of_day
        self.set_value dt
        @engine.heap.it.set_to dt
      end

      #
      #
      # Tell the datetime to check if it is today.
      #
      def msg_is_today
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        today = DtTools.is_today?( dt )
        @engine.heap.it.set_to today
        return today
      end

      #
      # Tell the datetime to check if it is in the future.
      #
      def msg_is_future
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        today = DtTools.is_future?( dt )
        @engine.heap.it.set_to today
        return today
      end

      #
      # Tell the datetime to check if it is in the past.
      #
      def msg_is_past
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        today = DtTools.is_past?( dt )
        @engine.heap.it.set_to today
        return today
      end

      #
      # Tell the datetime to check if it is yesterday.
      #
      def msg_is_yesterday
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        today = DtTools.is_yesterday?( dt )
        @engine.heap.it.set_to today
        return today
      end

      #
      # Tell the datetime to check if it is tomorrow.
      #
      def msg_is_tomorrow
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        today = DtTools.is_tomorrow?( dt )
        @engine.heap.it.set_to today
        return today
      end

      #
      # Tell the datetime to check if it is this week.
      #
      def msg_is_this_week
        dt = DtTools.parse_value( @engine, self.value, self.class.typename )
        return false unless dt

        today = DtTools.is_this_week?( dt )
        @engine.heap.it.set_to today
        return today
      end

      #
      # Set to the current date and time.
      #
      def msg_now
        self.set_value( DateTime.now )
        @engine.heap.it.set_to self.value
      end

      #
      # Format the date and time.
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
          :description => 'A reference to a date and time. The default ' \
            "format is: #{DEFAULT_FORMAT}. Note that you can put a " \
            'datetime into a date or time object. You can also put a ' \
            'Chronic phrase into the datetime.',
          :messages => [
            'now — Set to the current system date and time.',
            'add {amount} — Add the amount to the date and time: a number and a unit, such as "90 minutes" or "3 months". Units: second, minute, hour, day, week, fortnight, month, year (singular or plural). A number with no unit is days, with a warning. Changes the value, and puts the new value in it.',
            'sub {amount} — Subtract the amount from the date and time, written as for add. Changes the value, and puts the new value in it.',
            'is_today — Is the datetime today? It will be true or false.',
            'is_past — Is the datetime in the past? It will be true or false.',
            'is_future — Is the datetime in the future? It will be true or false.',
            'is_yesterday — Is the datetime yesterday? It will be true or false.',
            'is_tomorrow — Is the datetime tomorrow? It will be true or false.',
            'is_this_week — Is the datetime during this week? It will be true or false.',
            'begin_day — Set the datetime to the start of the day.',
            'end_day — Set the datetime to the end of the day.',
            'begin_week — Set the datetime to the start of the week.',
            'end_week — Set the datetime to the end of the week.',
            'begin_month — Set the datetime to the start of the month.',
            'end_month — Set the datetime to the end of the month.',
            'begin_year — Set the datetime to the start of the year.',
            'end_year — Set the datetime to the end of the year.',
            'format {fmt} — Format the date and time using a strftime-style format string. Default if none given: %Y-%m-%d %H:%M:%S. It will have the formatted string.'
          ],
          :errors => [
            "Could not format {path}: '{fmt}' is not a format like '%Y-%m-%d %H:%M:%S'. — The format can't be used. The value is left as it is; it is false."
          ],
          :notes => 'A value that isn\'t a date and time is left with no value, with a warning. A clock time out of range (eg. \'25:99\') is used as a best guess, with a warning that shows the value used.',
          :examples => <<~EXAMPLES.strip
            #
            # Show the current date and time.
            #

            dt [can] :
              d [datetime] :
              on_load [script] :
                tell dt.d to now
                show dt.d
              next [script] : put '1 week from now' into dt.d
          EXAMPLES
        }
      end

    end
  end
end

