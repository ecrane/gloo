# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2024 Eric Crane.  All rights reserved.
#
# The running app: the kind of app gloo is running, and the app object
# that's running it ([shell], [svr], [desktop]; see Gloo::Core::AppObj).
# The engine always has one. Until an app object starts, it's the
# interpreter itself, with no object: it runs the files, or the prompt.
# There is only ever one running app.
#

module Gloo
  module App
    class RunningApp

      # The kind of app when no app object has started.
      INTERPRETER = 'interpreter'.freeze

      # The kind of app for an app object that doesn't say (one that
      # doesn't include Gloo::Core::AppObj yet, like gloo-web's [svr]).
      APP = 'app'.freeze

      attr_reader :obj, :db_time

      #
      # The interpreter as the running app: no app object.
      #
      def self.interpreter( engine )
        return new( nil, engine )
      end

      #
      # Set up the running app for the given object, or for the
      # interpreter when there's none.
      #
      def initialize( obj, engine )
        @engine = engine
        @log = @engine.log
        @obj = obj

        # Does the app object want to hear about value changes? Asked
        # once here, so each change costs one check.
        @listens = !obj.nil? && obj.respond_to?( :value_changed )

        @db_clients = {}
      end

      #
      # An object's value changed: tell the app object, if it listens
      # (gloo-desktop updates the control showing the object). Nothing
      # for the interpreter.
      #
      def value_changed( obj )
        @obj.value_changed( obj ) if @listens
      end

      #
      # Is an app object running, rather than the interpreter?
      #
      def app?
        return !@obj.nil?
      end

      #
      # The kind of app: the app object's (cli, web, desktop), or
      # interpreter.
      #
      def kind
        return INTERPRETER unless app?
        return @obj.app_kind if @obj.respond_to?( :app_kind )

        return APP
      end

      #
      # The app's code (for log files and settings), or nil: the app
      # object's, or for the interpreter, the app folder's name if gloo
      # was run with one.
      #
      def code
        return @obj.app_code if @obj.respond_to?( :app_code )

        return Gloo::Core::AppObj.folder_code( @engine )
      end

      #
      # The clock that runs timers: the app object's if it has its own
      # (gloo-desktop will), otherwise the interpreter's.
      #
      def clock
        return @obj.clock if app? && @obj.respond_to?( :clock )

        return @engine.clock
      end

      #
      # Can the running app render web pages (gloo-web's [svr])?
      #
      def web?
        return app? && @obj.respond_to?( :embedded_renderer )
      end

      #
      # Start the running app: the app object's start. Nothing to start
      # for the interpreter.
      #
      def start
        return unless app?

        obj.start
        @log.debug "running app started for #{@obj.pn}"
      end

      #
      # The running app has been stopped: the app object's stop.
      #
      def stop
        return unless app?

        obj.stop
        @log.debug "running app stopped for #{@obj.pn}"
      end


      # ---------------------------------------------------------------------
      #    DB function timer
      # ---------------------------------------------------------------------

      # 
      # Add the given time to the db time.
      #
      def add_db_time time
        @db_time = 0 unless @db_time
        @db_time += time
      end

      # 
      # Reset the db time to zero
      # 
      def reset_db_time
        @db_time = 0
      end


      # ---------------------------------------------------------------------
      #    Cached Database Connections
      # ---------------------------------------------------------------------

      # 
      # Cache the given DB client for the given object.
      # 
      def cache_db_client( obj, client )
        @db_clients[ obj.pn ] = client
      end

      # 
      # Get the DB client for the given object.
      # 
      def db_client_for_obj( obj )
        return @db_clients[ obj.pn ]
      end


      # ---------------------------------------------------------------------
      #    Running app helpers
      # ---------------------------------------------------------------------

      #
      # Create a table renderer if the web server core lib is loaded.
      #
      def create_table_renderer
        # Only a web app renders tables (and the interpreter is always
        # a running app now).
        return nil unless web?

        return WebSvr::TableRenderer.new( @engine )
      end

    end
  end
end