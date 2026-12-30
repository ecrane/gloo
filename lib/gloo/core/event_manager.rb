# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# The Event Manager.
# Run scripts in response to pre-defined events.
#

module Gloo
  module Core
    class EventManager

      #
      # Set up the event manager.
      #
      def initialize( engine )
        @engine = engine
        @engine.log.debug 'event manager intialized...'
      end

      #
      # Run one event's script. Every event's scripts are run here, so
      # the round-trip check can turn them all off (see
      # test/round_trip_check.rb). Which on_load scripts to run, and
      # when, is up to Gloo::Persist::LoadEvents.
      #
      def run_script( script )
        @engine.log.debug "#{script.name} event"
        Gloo::Exec::Dispatch.message( @engine, 'run', script )
      end

      #
      # Run on_unload scripts in the object that will be unloaded.
      #
      def on_unload( obj )
        return unless obj

        run_scripts( 'on_unload', [ obj ] )
      end

      #
      # Run on_reload scripts in the objects that will be reloaded.
      #
      def on_reload( *objs )
        run_scripts( 'on_reload', objs.compact )
      end

      #
      # Run on_save scripts in the object that is being saved.
      #
      def on_save( obj )
        return unless obj

        @engine.log.debug 'on_save event'
        arr = Gloo::Core::ObjFinder.by_name( @engine, 'on_save', obj )
        arr.each { |o| run_script( o ) }
      end

      #
      # Run on_quit scripts in any open objets.
      # If no obj is given the script will be run in root.
      #
      def on_quit
        @engine.log.debug 'on_quit event'
        arr = Gloo::Core::ObjFinder.by_name( @engine, 'on_quit' )
        arr.each { |o| run_script( o ) }
      end

      # 
      # Run the on_error scripts in any open objects.
      # For each on_error script found, look for the error_data container
      # and set the error message, backtrace, kind (syntax or runtime)
      # and location -- each only if error_data has that child.
      # 
      def on_error msg, backtrace, kind = Gloo::Core::Error::RUNTIME, location = nil
        @engine.log.debug 'on_error event'
        arr = Gloo::Core::ObjFinder.by_name( @engine, 'on_error' )
        arr.each do |o|
          data = o.parent.find_child 'error_data'
          if data
            data.find_child( 'message' )&.set_value msg
            data.find_child( 'backtrace' )&.set_value backtrace
            data.find_child( 'kind' )&.set_value kind
            data.find_child( 'location' )&.set_value location
          end

          run_script( o )
        end
      end

      #
      # Run the on_exception scripts in any open objects.
      # For each on_exception script found, look for the exception_data
      # container and set the exception message and backtrace.
      #
      def on_exception msg, backtrace
        @engine.log.debug 'on_exception event'
        arr = Gloo::Core::ObjFinder.by_name( @engine, 'on_exception' )
        arr.each do |o|
          data = o.parent.find_child 'exception_data'
          if data
            data.find_child( 'message' ).set_value msg
            data.find_child( 'backtrace' ).set_value backtrace
          end

          run_script( o )
        end
      end

      private

      #
      # Run the event's scripts in the objects, once each: an object can
      # be in another one given. A script unloaded by one before it isn't
      # run. A top-level script with the event's name is an object of its
      # own, so it counts as being in itself.
      #
      def run_scripts( event, objs )
        scripts = objs.flat_map do |obj|
          own = obj.name == event && obj.parent&.root? ? [ obj ] : []
          own + Gloo::Core::ObjFinder.by_name( @engine, event, obj )
        end
        scripts.uniq( &:object_id ).each do |script|
          run_script( script ) if @engine.heap.holds?( script )
        end
      end

    end
  end
end
