# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# A looping construct...do something for each whatever in something.
# This object has several possible uses:
#   - each child in a container
#   - each word in a string
#   - each line in a string
#   - each file in a directory
#   - each git repo in a directory
#

module Gloo
  module Objs
    class Each < Gloo::Core::Obj

      KEYWORD = 'each'.freeze
      KEYWORD_SHORT = 'each'.freeze
      WORD = 'word'.freeze
      DO = 'do'.freeze
      IN = 'IN'.freeze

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
      # Get the URI from the child object.
      # Returns nil if there is none.
      #
      def in_value
        return find_child_value IN
      end

      #
      # Run the do script once. Returns true if a break loop in it
      # ended the run, so the loop should stop. A plain break ends only
      # the do script, and the loop goes on.
      #
      def run_do
        o = find_child DO
        return false unless o

        Gloo::Exec::Dispatch.message( @engine, 'run', o )
        return o.respond_to?( :broke_loop? ) && o.broke_loop?
      end

      #
      # Did a return with a value end the do script's last run?
      #
      def do_returned?
        o = find_child DO
        return o.respond_to?( :returned? ) && o.returned?
      end


      # ---------------------------------------------------------------------
      #    Children
      # ---------------------------------------------------------------------

      #
      # Does this object have children to add when an object
      # is created in interactive mode?
      # This does not apply during obj load, etc.
      #
      def add_children_on_create?
        return true
      end

      #
      # Add children to this object.
      # This is used by containers to add children needed
      # for default configurations.
      #
      def add_default_children
        fac = @engine.factory
        fac.create_string WORD, '', self
        fac.create_string IN, '', self
        fac.create_script DO, '', self
      end


      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + [ 'run' ]
      end

      # Run the system command.
      def msg_run
        if EachChild.use_for?( self )
          EachChild.new( @engine, self ).run
        elsif EachWord.use_for?( self )
          EachWord.new( @engine, self ).run
        elsif EachLine.use_for?( self )
          EachLine.new( @engine, self ).run
        elsif EachFile.use_for?( self )
          EachFile.new( @engine, self ).run
        elsif EachDir.use_for?( self )
          EachDir.new( @engine, self ).run
        # elsif EachRepo.use_for?( self )
        #   EachRepo.new( @engine, self ).run
        else
          @engine.err "Not set up to run each for that target."
        end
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
          :description => 'Perform an action for each item in a ' \
            'collection. There are several variations on this object ' \
            'type, determined by which named child is present: each ' \
            'child object in a container, each word in a string, each ' \
            'line in a block of text, each file in a folder, or each ' \
            'directory in a folder.',
          :children => [
            'in — The collection or source to iterate over (a container, string, or folder path, depending on variation): an alias to it, or the collection itself declared inline (in [can] : with its children below).',
            'do (script) — The action to perform for each item in the loop.',
            'One of the following, whose presence determines which kind of loop this is:',
            'child (alias) — iterate a container\'s children.',
            'word (string) — iterate the words in a string.',
            'line (string) — iterate the lines in a block of text. Each line comes without its line ending; a blank line is visited as an empty string.',
            'file (file) — iterate the files in a folder. Optional children: ext (string) limits to files of that extension, ignoring case; recursive (bool) walks the subfolders too; include_dirs (bool) lists folders as well as files.',
            'dir (file) — iterate the directories in a folder. Optional child: recursive (bool) walks the subfolders too.'
          ],
          :messages => [
            'run — Run the loop for each item in the collection.'
          ],
          :notes => 'When iterating a container\'s children, an ' \
            'optional group_by feature is available: add a group_by ' \
            '(string) child naming a property of each child, plus ' \
            'on_group_start / on_group_end (script) children — those ' \
            'scripts run whenever the group_by value changes, letting ' \
            'you aggregate results in groups. A group is a run of ' \
            'children in a row with the same value, so sort the ' \
            'container by that child first (sort name). ' \
            'When iterating files or directories, the in folder may be ' \
            'given with or without a trailing slash, may start with ~ ' \
            'for the home folder, and may include ' \
            'wildcards: in: /notes/**/ walks every subfolder, and ' \
            'in: /projects/*/docs/ looks in each project\'s docs folder. ' \
            'Wildcards combine with ext, recursive and include_dirs. ' \
            'Paths are full paths, sorted, with each folder before ' \
            'what is in it. Hidden files and folders are skipped, and ' \
            'a recursive walk does not go into symlinked folders.',
          :examples => <<~EXAMPLES.strip
            #
            # Show each child in a container.
            #
            each_child [can] :

            # Iterator on children of a container.
              for [each] :
                child [alias] :
                in [alias] : each_child.objs
                do [script] : show ^.child

              # Data
              objs [can] :
                1 [string] : one
                2 [string] : two
                3 [string] : three

              # Run the iterator.
              on_load [script] :
                show 'showing children in container' in white
                tell each_child.for to run

            #
            # Show every markdown file in a folder tree.
            #
            notes [each] :
              file [file] :
              in [file] : /my/notes/
              ext [string] : md
              recursive [bool] : true
              do [script] : show ^.file
          EXAMPLES
        }
      end

    end
  end
end
