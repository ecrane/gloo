# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# The Object Heap.
# The collection of objects that are currently in play in
# the running engine.
#

module Gloo
  module Core
    class Heap

      # The context is a reference to an object, usually a container.
      # The context will be the root by default.
      attr_reader :context

      attr_reader :it, :root, :error

      # The last number given to a copy, by where the copies are (Copies).
      attr_reader :copy_numbers

      #
      # Set up the object heap.
      #
      def initialize( engine )
        @engine = engine
        @engine.log.debug 'object heap intialized...'

        @root = Gloo::Objs::Container.new( @engine )
        @root.name = 'root'

        @context = Pn.root @engine
        @it = It.new
        @error = Error.new
        @copy_numbers = {}
      end

      #
      # Unload the given obj--remove it from the heap. It and what's in
      # it are told they're leaving (see Obj#leaving_heap). The container
      # copies are in (Copies) goes with the last of them.
      #
      def unload( obj )
        can = obj.parent.nil? ? @root : obj.parent
        return unless can

        obj.leaving_heap
        can.remove_child obj
        can.parent&.remove_child( can ) if can.holds_copies? && can.child_count.zero?
      end

      #
      # Is there one or more errors?
      #
      def error?
        return @error.error_count.positive?
      end

    end
  end
end
