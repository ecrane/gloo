# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# Helper class takes an object and writes it to a file.
#

module Gloo
  module Persist
    class FileStorage

      NO_OBJECTS_WARNING = 'No objects in file; nothing loaded from '.freeze

      attr_reader :obj, :pn, :roots, :source_doc, :aside

      #
      # Set up a file storage for an object. source_doc is optional --
      # pass one already built (eg. a subtree just extracted into this
      # file by save {obj} to {path}) so this file's saves rewrite it
      # in place instead of falling back to plain regeneration; a
      # bare/never-loaded FileStorage leaves it nil.
      #
      def initialize( engine, pn, obj = nil, source_doc = nil )
        @engine = engine
        @obj = obj
        @pn = pn
        @roots = obj ? [ obj ] : []
        @source_doc = source_doc

        # The names of the roots unloaded while others stay loaded.
        @aside = []
      end

      #
      # Is this the storage for the file at the path? The same file can
      # have several: through a link, or in other letter case on a Mac.
      # Files on disc are only looked at when the names match.
      #
      def for_file?( path )
        return true if @pn == path
        return false unless File.basename( @pn ).casecmp?( File.basename( path ) )

        return File.identical?( @pn, path )
      end

      #
      # The full path of the object the file declares: cfg.sub for a file
      # that starts cfg.sub [can], where the object loaded is cfg.
      #
      def obj_path
        node = @source_doc&.roots&.find( &:obj )
        return ( node ? node.obj : @obj ).pn
      end

      #
      # Save the object to the file. batch, when given, carries the
      # SaveIndex shared by a save of several files -- see
      # PersistMan#save_batch and FileSaver. Returns the source document
      # for what was written.
      #
      def save( batch = nil )
        fs = FileSaver.new( @engine, @pn, @obj, @source_doc, batch )
        return fs.save
      end

      #
      # The file was just saved: keep the source document for what was
      # written, with each declaration remembering its object's place and
      # value as saved.
      #
      def saved( doc )
        @source_doc = doc
        doc.obj_nodes.each( &:remember )
      end

      #
      # This file no longer owns obj as one of its roots -- eg. it was
      # just extracted into a different file via save {obj} to {path}.
      # Drops it from roots, and re-points the file's primary obj at
      # whatever root remains (nil if none left), so a later
      # single-object reload/save doesn't act on a root that's moved
      # elsewhere.
      #
      def drop_root( obj )
        @roots.delete( obj )
        @obj = @roots.first if @obj&.equal?( obj )
      end

      #
      # One of the file's roots is being unloaded: the file keeps its
      # text, so a save of the others leaves it as it was.
      #
      def set_aside( root )
        @source_doc&.set_aside( root )
        drop_root( root )
        @aside |= [ root.name ]
      end

      #
      # Load the object from the file.
      # A file that has no objects (empty, comments only, or only
      # 'load lib' lines) isn't an error, so it's reported as a
      # warning. A file that couldn't be found was already reported
      # by the loader. earlier is the file's source document if it's
      # loaded already, so what it put in the heap isn't added twice.
      #
      def load( earlier = nil )
        fl = FileLoader.new( @engine, @pn, earlier )
        fl.load
        @obj = fl.obj
        @roots = fl.roots
        @source_doc = fl.source_doc
        if @obj
          @engine.log.debug "Loaded object: #{@obj.name}"
        elsif fl.found?
          @engine.warn "#{NO_OBJECTS_WARNING}#{@pn}"
        end
      end

    end
  end
end
