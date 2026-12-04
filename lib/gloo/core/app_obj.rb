# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What every app object shares: [shell] (gloo-cli), [svr] (gloo-web)
# and [desktop] (gloo-desktop). Included in the object's class:
#
#   class Shell < Gloo::Core::Obj
#     include Gloo::Core::AppObj
#
# Started, the object becomes the running app (see
# Gloo::App::RunningApp): the engine calls its start and stop. Until
# one starts, the interpreter is the running app.
#
# An app object can have two children:
#   code  The app's code, for its log files and settings. Blank means
#         the name of the app's folder (gloo --app {folder}).
#   name  The app's name, for display. Blank means the code.
#
# (Every object already has a Ruby name, its own object name, so the
# app's name is read with app_name.)
#

module Gloo
  module Core
    module AppObj

      CODE = 'code'.freeze
      NAME = 'name'.freeze

      #
      # The kind of app, for display and logs: 'cli', 'web' or
      # 'desktop'. Each app object says which.
      #
      def app_kind
        raise 'this method should be overriden'
      end

      #
      # The app's code: the code child's value, or if that's blank, the
      # name of the app's folder. Nil when there's neither (gloo wasn't
      # run with --app).
      #
      def app_code
        code = find_child_value( CODE ).to_s.strip
        return code unless code.empty?

        return Gloo::Core::AppObj.folder_code( @engine )
      end

      #
      # The app's name, for display: the name child's value, or if
      # that's blank, the code.
      #
      def app_name
        name = find_child_value( NAME ).to_s.strip
        return name unless name.empty?

        return app_code
      end

      #
      # Is this the running app?
      #
      def running_app?
        return @engine.running_app.obj.equal?( self )
      end

      #
      # Make this the running app: the engine calls its start.
      #
      def start_as_running_app
        @engine.start_running_app( self )
      end

      #
      # This app has ended: it's no longer the running app, and the
      # interpreter is again. Does nothing if it isn't the running app.
      #
      def end_as_running_app
        @engine.stop_running_app if running_app?
      end

      #
      # The code as part of a file name ({code}.log,
      # {code}.settings.gloo, {code}.private.gloo): anything but letters,
      # digits, '-', '_' and '.' becomes '_', so a code can't reach
      # outside its folder.
      #
      def self.file_code( code )
        return code.to_s.strip.gsub( /[^\w.-]/, '_' )
      end

      #
      # The code taken from the app's folder (gloo --app {folder}), or
      # nil when gloo wasn't run with an app folder.
      #
      def self.folder_code( engine )
        path = engine.args&.app_path
        return nil if path.nil? || path.strip.empty?

        return File.basename( File.expand_path( path ) )
      end

    end
  end
end
