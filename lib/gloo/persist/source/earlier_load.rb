# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What a file declared the last time it was loaded (or saved), for
# loading it again. What's already loaded is kept: a script isn't given
# its lines a second time, nor an array its items, and a value changed
# since is still known to be changed, so a save writes it.
#

module Gloo
  module Persist
    module Source
      class EarlierLoad

        #
        # Set up with the file's source document as it was, or nil if the
        # file wasn't loaded before.
        #
        def initialize( doc )
          @nodes = {}.compare_by_identity
          doc&.obj_nodes&.each { |node| ( @nodes[ node.obj ] ||= [] ) << node if node.obj }
        end

        #
        # Did the file declare this object before?
        #
        def declared?( obj )
          return @nodes.key?( obj )
        end

        #
        # Does the object still hold what the file gave it before, and
        # does the file still say the same? (1.50 and 1.5 are the same.)
        #
        def unchanged?( obj, value )
          node = @nodes[ obj ]&.first
          return false unless node

          return node.raw_value == value && !node.changed?
        end

        #
        # The item the file declared before at a position in an array, or
        # nil if it had none there. It may have been taken out of the
        # array since; a save then drops it from the file.
        #
        def item( array, position )
          node = @nodes[ array ]&.first
          return nil unless node

          return node.children.grep( ObjNode )[ position ]&.obj
        end

        #
        # The file has been loaded again: give each declaration in the
        # new document what was known about its object's saved value.
        #
        def carry_into( doc )
          return if @nodes.empty?

          doc.obj_nodes.each do |node|
            before = @nodes[ node.obj ]
            carry( node, before ) if before
          end
        end

        private

        #
        # One declaration. If its text is the same, so is the value it
        # stands for. If the file was edited, and doesn't say what the
        # object holds, the object's value counts as changed.
        #
        def carry( node, before )
          same = before.find { |b| b.raw == node.raw }
          return node.snapshot = same.snapshot if same

          node.unlike_file! unless says_the_same?( node )
        end

        #
        # Does the declaration, as the file has it now, say what its
        # object holds?
        #
        def says_the_same?( node )
          return node.body_lines == node.lines_held if node.block_style == :body

          return node.obj.value.to_s == node.raw_value.to_s
        end

      end
    end
  end
end
