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
      # The context: a reference to an object, usually a container, that
      # @. paths start from. Each running script has its own, which
      # starts as its caller's and goes when it ends (ExecEnv#push_script).
      # With no script running it's the prompt's, root by default.
      #
      def context
        return running_script&.context || @context
      end

      #
      # Set the context, for the running script or, if there's none, the
      # prompt. Takes a new Pn each time: the old one may be shared with
      # a script's caller, so it's never changed in place.
      #
      def context=( pn )
        script = running_script
        script ? script.context = pn : @context = pn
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
      # Is the object on the heap: under the root, by way of its parents?
      #
      def holds?( obj )
        until obj.nil? || obj.equal?( @root )
          parent = obj.parent
          return false unless parent&.children&.any? { |c| c.equal?( obj ) }

          obj = parent
        end
        return !obj.nil?
      end

      #
      # Is there one or more errors?
      #
      def error?
        return @error.error_count.positive?
      end

      private

      #
      # The script now running, or nil. The heap is made before the
      # execution environment.
      #
      def running_script
        return @engine.exec_env&.running_script
      end

    end
  end
end
