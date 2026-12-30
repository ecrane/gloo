# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# The persistence manager.
# Keeps a collection of object-file mappings, and then
# uses mappings to know how/where to save updated objects.
#

module Gloo
  module Persist
    class PersistMan

      attr_reader :maps, :mech

      PATH_EXISTS_ERR = 'Will not overwrite a file not already saved there: '.freeze
      RELOAD_DIRTY_WARNING = 'Reloading will discard unsaved changes in: '.freeze
      NOT_SAVED_WARNING = 'Not saved (no file yet): '.freeze

      #
      # Constructor for the persistence manager.
      #
      def initialize( engine )
        @engine = engine
        @maps = []
        @mech = @engine.platform.get_file_mech( @engine )
        @load_events = LoadEvents.new( @engine, self )
      end

      #
      # Save one object to the file, or every open file if no name is
      # given.
      #
      def save( name = '' )
        name.blank? ? save_all : save_one( name )
      end

      #
      # Save every open file. A new top-level object has no file to go
      # in, so it isn't saved; warn, naming each one.
      #
      def save_all
        save_batch( @maps )
        warn_unsaved_roots
      end

      #
      # Warn about top-level objects no file declares (made since load),
      # which a bare save leaves out.
      #
      def warn_unsaved_roots
        index = Gloo::Persist::SaveIndex.new( @engine, @maps )
        names = @engine.heap.root.children.reject { |o| index.placed?( o ) }.map( &:name )
        return if names.empty?

        how = names.size == 1 ? "save #{names.first}" : 'save {name} for each'
        @engine.warn "#{NOT_SAVED_WARNING}#{names.join( ', ' )}. Use #{how}."
      end

      #
      # Save the given object: every file that owns a declaration in
      # its root's tree (usually one -- more when the root is a
      # multi-file namespace). If it isn't mapped to any file yet, it's
      # saved fresh to a default path derived from its root's name.
      #
      def save_one( name )
        obj = resolve_for_save( name )
        return unless obj

        fs_list = find_file_storages( obj )
        return save_new( obj, @mech.resolve_save_path( root_of( obj ).name, save_folder ) ) if fs_list.empty?

        @engine.event_manager.on_save obj
        save_batch( fs_list )
      end

      #
      # Save the given object to an explicit path. Registers the
      # mapping so a future bare save includes it. Refuses to overwrite
      # a file that exists but isn't already mapped to this object.
      #
      # Unlike a bare save, this extracts: obj's own declaration (and
      # its descendants) move out of whichever file currently owns
      # them into the new file -- they don't stay declared in both
      # places. An object with no file of its own yet (brand new, or
      # already mapped as part of some root shared with unrelated
      # objects) is simply written fresh; nothing to remove.
      #
      def save_to( name, path )
        obj = resolve_for_save( name )
        return unless obj

        pn = @mech.resolve_save_path( path, save_folder )
        mapped = storage_for( pn )
        return save_mapped( obj, mapped, pn ) if mapped
        return @engine.err( "#{PATH_EXISTS_ERR}#{pn}" ) if @mech.exist?( pn )

        extract_to( obj, pn )
      end

      #
      # Load the object(s) from the file (or files, for a wildcard).
      # Returns true if at least one object was loaded, false if the
      # name couldn't be resolved to any file or nothing loaded --
      # a missing/unresolvable file is reported via engine.err rather
      # than failing silently.
      #
      # A relative name is looked for in the given folders, in order
      # (the load verb passes search_folders). Without them (a file
      # named on the command line, the app's start file) it's looked
      # for as given, then in the project folder and gloo home.
      #
      # Each file's on_load scripts run before the next file is loaded.
      # If one of them quits gloo, the rest of the files aren't loaded.
      #
      def load( name, folders = nil )
        pns = get_full_path_names( name, folders )
        if pns.nil? || pns.empty?
          @engine.err( Gloo::Core::NotFound.file( name ) ) unless name.to_s.strip.empty?
          return false
        end

        loaded = false
        was_running = @engine.running
        pns.each do |pn|
          break if cut_short?( was_running )

          @engine.log.debug "Load file(s) at: #{pn}"
          begin
            fs = Gloo::Persist::FileStorage.new( @engine, pn )
            fs.load( storage_for( pn )&.source_doc )
            next unless fs.obj # a failed load -- don't map it

            map_file( fs )
            @load_events.loaded( fs )
            loaded = true
          rescue => ex
            @engine.handle_exception( ex )
          end
        end
        return loaded
      end

      # 
      # Unload all loaded objects.
      # The engine  is reset to a clean state.
      # 
      def unload_all
        all_roots.each { |obj| obj.msg_unload if @engine.heap.holds?( obj ) }
        @engine.reset_state
      end

      # 
      # The given object is unloading.
      # Do any necessary clean up here.
      # This is used to unload a single object and comes from a
      # message sent to the object.
      # 
      def unload( obj )
        @engine.event_manager.on_unload obj
        # Every file that declares this object as a root (more than one
        # for the namespace pattern), or one in it (saved to a file of
        # its own), no longer has it loaded.
        @maps.each { |fs| roots_in( fs, obj ).each { |root| fs.set_aside( root ) } }
        @engine.heap.unload obj
        # A file with nothing left loaded is done with.
        @maps.reject! { |fs| fs.roots.empty? }
      end

      #
      # Reload all objects.
      # First send a message to each object to let it know it is being reloaded.
      # Then let the engine restart to reload the files.
      #
      def reload_all
        return unless @maps

        @maps.each { |fs| warn_if_dirty( fs ) }
        @engine.event_manager.on_reload( *all_roots )

        # Actual unloading is done in the engine.restart.
        @engine.restart
      end

      #
      # Re-load the given object from file.
      # This is used to reload a single object and comes from a
      # message sent to the object.
      #
      # Every file that declares it is read again, in the order they were
      # loaded. Anything else in those files stays as it is. Then the
      # object's on_load scripts run, as for a load.
      #
      def reload( obj )
        files = @maps.select { |fs| roots_in( fs, obj ).any? }
        return if files.empty?

        path = obj.pn
        files.each { |fs| warn_if_dirty( fs ) }
        @engine.event_manager.on_reload obj
        @engine.heap.unload obj
        files.each { |fs| read_again( fs ) }
        @load_events.reloaded( files, path )
      end

      #
      # Find every FileStorage that owns a declaration in the given
      # object's root -- usually one, more when the root is shared
      # across files (the multi-file namespace pattern).
      #
      def find_file_storages( obj )
        root = root_of( obj )
        return @maps.select { |fs| fs.roots.include?( root ) }
      end

      #
      # The storage for a file that's loaded already, or nil.
      #
      def storage_for( path )
        return @maps.find { |fs| fs.for_file?( path ) }
      end

      #
      # Should a load go no further: has gloo been told to quit since the
      # load started (was it running then?), or been restarted or emptied
      # (with a new persistence manager)?
      #
      def cut_short?( was_running )
        return true if was_running && !@engine.running

        return !@engine.persist_man.equal?( self )
      end

      #
      # The path of the file an object was loaded from, or nil if it
      # didn't come from one. Walks up from the object to the first one
      # a loaded file declares, so an object created at runtime under a
      # loaded one gets that file. When several files declare it (a
      # namespace container), the first one loaded wins.
      #
      def source_file_of( obj )
        declared = @maps.map { |fs| [ fs, declared_by( fs ) ] }
        o = obj
        while o && !o.root?
          match = declared.find { |_, owned| owned.key?( o ) }
          return match.first.pn if match

          o = o.parent
        end
        return nil
      end


      #
      # Get the full path and name of the file, looking for a relative
      # name in the given folders (see load).
      #
      def get_full_path_names( name, folders = nil )
        return nil if name.strip.empty?

        if name.strip[ -1 ] == '*'
          return @mech.get_all_files_in( name[ 0..-2 ], folders )
        else
          return @mech.expand( name, folders )
        end
      end

      #
      # Where the load verb looks for a relative name, in order.
      # In App mode the app folder comes first, so an app's names
      # mean the same thing in every one of its files. Otherwise the
      # folder next to the loading file comes first, then the projects
      # folder (the project_path setting). The gloo home is last.
      #
      def search_folders
        near = near_folder
        project = @engine.settings.project_path
        home = @engine.settings.user_root
        folders = if @engine.mode == Gloo::App::Mode::APP
                    [ project, near, home ]
                  else
                    [ near, project, home ]
                  end
        return folders.compact.uniq
      end

      #
      # Where a new file saved with a relative name goes: the first
      # place a relative load looks (see search_folders). That's the
      # app folder in App mode; otherwise next to the saving script's
      # file, or the working folder for a command typed at the prompt,
      # or the projects folder for a script that didn't come from a file.
      #
      def save_folder
        return search_folders.first
      end

      #
      # The folder "next to" the line now running: the folder of the
      # file the running script came from (the same folder source_dir
      # gives). A command typed at the prompt has no file, so it's the
      # working folder. A script that didn't come from a file has none.
      #
      def near_folder
        script = @engine.exec_env.running_script
        return Dir.pwd unless script

        path = source_file_of( script.obj )
        return path ? File.dirname( path ) : nil
      end

      #
      # Check to see if a given path name refers to a gloo object file.
      #
      def gloo_file?( name )
        return @mech.valid?( name )
      end

      #
      # Get the default file extention.
      #
      def file_ext
        return @mech.file_ext
      end

      #
      # Print out all object - persistance mappings.
      # This is a debugging tool.
      #
      def show_maps
        @maps.each do |o|
          puts " \t #{o.pn} \t #{o.obj.name}"
        end
      end

      private

      #
      # Add a file just loaded to the list. A file has one entry: loaded
      # again, the new one takes the old one's place. With two, a save
      # would write the file twice, the second time with old text.
      #
      def map_file( file )
        earlier = storage_for( file.pn )
        earlier ? @maps[ @maps.index( earlier ) ] = file : @maps << file
      end

      #
      # Every loaded file's top-level objects, once each, in load order.
      #
      def all_roots
        return @maps.flat_map( &:roots ).uniq( &:object_id )
      end

      #
      # The file's roots that are the object, or are in it.
      #
      def roots_in( file, obj )
        return file.roots.select { |root| within?( root, obj ) }
      end

      #
      # Read a loaded file again, for a reload. What's still loaded is
      # kept, and a root unloaded before stays unloaded.
      #
      def read_again( file )
        top = @engine.heap.root
        gone = file.aside.reject { |name| top.contains_child?( name ) }
        file.load( file.source_doc )
        gone.each do |name|
          root = top.find_child( name )
          next unless root

          file.set_aside( root )
          @engine.heap.unload( root )
        end
      end

      #
      # Is the object the container, or somewhere in it?
      #
      def within?( obj, container )
        return obj.pn == container.pn || obj.pn.start_with?( "#{container.pn}." )
      end

      #
      # Resolve a name to an object for saving, reporting an error and
      # returning nil if it can't be found.
      #
      def resolve_for_save( name )
        obj = Gloo::Core::Pn.new( @engine, name ).resolve
        @engine.err( Gloo::Core::NotFound.object( name ) ) unless obj
        return obj
      end

      #
      # Walk up to the top-level declared object that contains obj --
      # its parent is the heap root, not another declared object.
      #
      def root_of( obj )
        o = obj
        o = o.parent until o.parent.nil? || o.parent.root?
        return o
      end

      #
      # Save a set of files as one batch, with one index of what every
      # loaded file declares: each file writes back its own declarations
      # and leaves other files' alone, and a new or moved object is
      # written once, by the file its parent's first declaration is in.
      # A file an object moved into is saved too, so the object isn't
      # dropped from one file without being written to another. Each
      # file then keeps a source document for what was written.
      #
      def save_batch( files )
        index = Gloo::Persist::SaveIndex.new( @engine, @maps )
        files = with_move_targets( files, index )
        saved = files.map { |fs| [ fs, fs.save( :index => index ) ] }
        saved.each { |fs, doc| fs.saved( doc ) }
      end

      #
      # The files to save, plus any file an object declared in one of
      # them has moved into.
      #
      def with_move_targets( files, index )
        all = files.dup
        files.each do |fs|
          next unless fs.source_doc

          fs.source_doc.obj_nodes.each do |node|
            next if index.standing?( node ) || !attached?( node.obj )

            target, = index.writer_for( node.obj.parent )
            all << target if target && !all.include?( target )
          end
        end
        return all
      end

      #
      # Is the object attached to a parent (it was moved, not deleted)?
      #
      def attached?( obj )
        return false unless obj&.parent

        return obj.parent.children.any? { |c| c.equal?( obj ) }
      end

      #
      # Every heap object fs's SourceDoc declares.
      #
      def declared_by( fs )
        owned = {}.compare_by_identity
        collect_owned( fs.source_doc&.children, owned )
        return owned
      end

      #
      # Recursively collect the objects declared by the given source
      # nodes into owned.
      #
      def collect_owned( nodes, owned )
        return unless nodes

        nodes.each do |node|
          next unless node.is_a?( Gloo::Persist::Source::ObjNode )

          if node.obj
            owned[ node.obj ] = true
            mark_shorthand_ancestors( node, owned )
          end
          collect_owned( node.children, owned )
        end
      end

      #
      # A nested-container shorthand declaration (a.b.c [type] :) only
      # records a source node for the leaf; the intermediate containers
      # (a, a.b) are real heap objects with no node of their own. Mark
      # them owned too, walking up from the leaf, so another file's save
      # doesn't see an intermediate as an orphan and adopt its whole
      # subtree.
      #
      def mark_shorthand_ancestors( node, owned )
        return unless node.name.include?( '.' )

        o = node.obj.parent
        while o && !o.root?
          owned[ o ] = true
          o = o.parent
        end
      end

      #
      # Save to a path that's already mapped to some file. If that
      # mapping is for a different root, it's a real collision -- the
      # path belongs to something else.
      #
      def save_mapped( obj, mapped, pn )
        return @engine.err( "#{PATH_EXISTS_ERR}#{pn}" ) unless mapped.roots.include?( root_of( obj ) )

        @engine.event_manager.on_save obj
        save_batch( [ mapped ] )
      end

      #
      # Save an object's root fresh to a new path, and register the
      # resulting mapping.
      #
      def save_new( obj, pn )
        @engine.event_manager.on_save obj
        fs = Gloo::Persist::FileStorage.new( @engine, pn, root_of( obj ) )
        fs.saved( fs.save )
        @maps << fs
      end

      #
      # Extract obj's declaration into a brand-new file at pn: pulled
      # out of whichever file currently owns it (that file loses it and
      # gets re-saved), or written fresh if it had no file of its own.
      # Both saves go through the same save_batch so each correctly
      # treats the other's declarations as "owned elsewhere" rather
      # than orphaned/new.
      #
      def extract_to( obj, pn )
        node, source_fs = Gloo::Persist::SubtreeExtractor.new( @engine ).extract( obj, @maps )
        return unless node

        @engine.event_manager.on_save obj
        source_doc = Gloo::Persist::Source::SourceDoc.new
        source_doc.children << node

        target_fs = Gloo::Persist::FileStorage.new( @engine, pn, obj, source_doc )
        @maps << target_fs
        # New file first: if writing it fails, the old file (source_fs)
        # hasn't been touched on disk yet, so nothing is lost.
        save_batch( [ target_fs, source_fs ].compact )
      end

      #
      # Warn (without blocking) if reloading fs would discard changes
      # that haven't been saved -- any object whose value no longer
      # round-trips to what's on disk.
      #
      def warn_if_dirty( fs )
        saver = Gloo::Persist::FileSaver.new( @engine, fs.pn, fs.obj, fs.source_doc )
        @engine.warn "#{RELOAD_DIRTY_WARNING}#{fs.pn}" if saver.dirty?
      end

    end
  end
end
