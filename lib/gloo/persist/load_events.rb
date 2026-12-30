# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Runs on_load scripts: those a file declares, when it's loaded, and
# those in an object, when it's reloaded. A file's scripts run in the
# order they're written, whichever root object they're in.
#
# An on_load can itself load or reload, so this keeps track of what's
# under way: loading a file that's still loading doesn't run its
# scripts again, and no on_load is started again while it's running.
#

module Gloo
  module Persist
    class LoadEvents

      ON_LOAD = 'on_load'.freeze

      #
      # Set up for a persistence manager.
      #
      def initialize( engine, persist_man )
        @engine = engine
        @persist_man = persist_man

        # The files whose scripts are being run now.
        @files = []
        # The paths of the scripts running now.
        @running = []
        # The paths of the scripts run so far, for each run under way.
        @done = []
      end

      #
      # The file has been loaded: run the on_load scripts it declares,
      # unless it's already being loaded, further out.
      #
      def loaded( file )
        return if @files.any? { |f| f.for_file?( file.pn ) }

        run( [ file ] )
      end

      #
      # The object at the path has been read again from the files: run
      # the on_load scripts in it.
      #
      def reloaded( files, path )
        run( files, path )
      end

      private

      #
      # Run the files' scripts one at a time: only those in the object at
      # the path, if there is one. Each script is looked for when its
      # turn comes, as the one before may have unloaded or reloaded it.
      # Stops if a script quits gloo.
      #
      def run( files, path = nil )
        was_running = @engine.running
        sizes = [ @files.size, @done.size ]
        @files.concat( files )
        @done << []
        until @persist_man.cut_short?( was_running )
          script = next_script( files, path )
          break unless script

          run_script( script )
        end
      ensure
        @files.pop( @files.size - sizes.first )
        @done.pop( @done.size - sizes.last )
      end

      #
      # Run one script. It counts as run for every run under way, so one
      # that a reload runs early isn't run a second time after.
      #
      def run_script( script )
        path = script.pn
        @done.each { |paths| paths << path }
        @running.push( path )
        @engine.event_manager.run_script( script )
      ensure
        @running.pop
      end

      #
      # The next script to run, or nil if there are no more.
      #
      def next_script( files, within )
        files.each do |file|
          found = scripts_in( @persist_man.storage_for( file.pn ) || file ).find do |script|
            path = script.pn
            next false if @done.last.include?( path ) || @running.include?( path )

            within.nil? || path == within || path.start_with?( "#{within}." )
          end
          return found if found
        end
        return nil
      end

      #
      # The on_load scripts the file declares, in file order: those still
      # there, and whose lines came from this file.
      #
      def scripts_in( file )
        return [] unless file.source_doc

        objs = file.source_doc.obj_nodes.map( &:obj ).compact.uniq( &:object_id )
        return objs.select do |obj|
          obj.name == ON_LOAD && @engine.heap.holds?( obj ) && from?( file, obj )
        end
      end

      #
      # Did the script's lines come from the file? When several declare
      # it, the first with any lines wins, and the others' are ignored.
      #
      def from?( file, obj )
        files = @persist_man.find_file_storages( obj )
        return true if files.size < 2

        first = files.find { |fs| gives_lines?( fs, obj ) }
        return first.nil? || first.equal?( file )
      end

      #
      # Does the file have lines for the script?
      #
      def gives_lines?( file, obj )
        return false unless file.source_doc

        return file.source_doc.obj_nodes.any? { |n| n.obj.equal?( obj ) && n.body_lines.any? }
      end

    end
  end
end
