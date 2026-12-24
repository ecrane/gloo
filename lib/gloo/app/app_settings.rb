# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# An app's settings: the values you choose, overriding the defaults in
# the app's own files. Two files in gloo's config folder, both optional:
#
#   {code}.settings.gloo  Kept in ~/gloo's git: the same on every machine.
#   {code}.private.gloo   Kept out of git: secrets, keys, and anything
#                         for this machine only. Applied second, so it
#                         wins when both set the same path.
#
#   # ~/gloo/app/scriptorium/app/consts.gloo -- the default
#   ROTATE_SECONDS [int] : 900
#
#   # ~/gloo/config/scriptorium.settings.gloo -- your choice
#   ROTATE_SECONDS [int] : 600
#
# Applied when the app object starts (Engine#start_running_app): the
# app's files are loaded by then, and its loop hasn't begun. The file
# is written like declarations, but it isn't loaded into the heap like
# other files (where the first declaration of a name wins): each object
# in it sets the value of the object at the same path in the app. A
# path the app doesn't have is a warning, and nothing is created. No
# files, nothing happens.
#

module Gloo
  module App
    class AppSettings

      FILE_NAME = '%s.%s.gloo'.freeze
      SETTINGS = 'settings'.freeze
      PRIVATE = 'private'.freeze

      # The files, in the order they're applied: a later one wins.
      KINDS = [ SETTINGS, PRIVATE ].freeze
      NOT_IN_APP_WARN = "Setting '%s' in %s isn't in the app; it was ignored.".freeze

      #
      # Set up the settings for the app with the given code.
      #
      def initialize( engine, code )
        @engine = engine
        @code = code
      end

      #
      # A settings file in gloo's config folder: {code}.settings.gloo, or
      # {code}.private.gloo for the private kind.
      #
      def file( kind = SETTINGS )
        name = format( FILE_NAME, Gloo::Core::AppObj.file_code( @code ), kind )
        return File.join( @engine.settings.config_path, name )
      end

      #
      # Apply the settings file, then the private one, if the app has a
      # code. A file that isn't there is skipped. Returns how many
      # settings were applied.
      #
      def apply
        return 0 if @code.to_s.strip.empty?

        return KINDS.sum { |kind| apply_file( file( kind ) ) }
      end

      #
      # Read a file into a scratch heap, not the app's, and return its
      # root. Nothing in it runs (no on_load). Its values are set quietly:
      # they aren't the app's yet. (gloo-desktop reads its window
      # positions with this too.)
      #
      def read( path )
        real = @engine.heap
        scratch = Gloo::Core::Heap.new( @engine )
        @engine.instance_variable_set( :@heap, scratch )
        @engine.without_sync do
          Gloo::Persist::FileLoader.new( @engine, path ).load
        end
        return scratch.root
      ensure
        @engine.instance_variable_set( :@heap, real )
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Apply one settings file, if it's there. Returns how many settings
      # were applied.
      #
      def apply_file( path )
        return 0 unless File.exist?( path )

        @engine.log.debug "Applying app settings from #{path}"
        count = 0
        each_setting( read( path ) ) do |obj_path, value|
          count += 1 if apply_one( obj_path, value, path )
        end
        @engine.log.info "Applied #{count} setting(s) from #{path}"
        return count
      end

      #
      # Each setting in the file: an object with no children, by its
      # path from the top of the file.
      #
      def each_setting( obj, path = nil, &block )
        obj.children.each do |child|
          child_path = path ? "#{path}.#{child.name}" : child.name
          if child.children.empty?
            yield child_path, child.value
          else
            each_setting( child, child_path, &block )
          end
        end
      end

      #
      # Set the value of the app's object at the path. True if it was
      # there; a warning naming the settings file if not.
      #
      def apply_one( path, value, file )
        target = Gloo::Core::Pn.new( @engine, path ).resolve
        unless target
          @engine.warn format( NOT_IN_APP_WARN, path, File.basename( file ) )
          return false
        end

        target.set_value( value )
        return true
      end

    end
  end
end
