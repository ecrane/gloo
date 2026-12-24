# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Independent copies of an object (a definition), made while gloo runs:
# an open document, one call of a recursive function. For a feature (an
# object type, here or in a core library) to use; scripts have no way to
# copy an object themselves.
#
#   @copies = Gloo::Core::Copies.new( @engine, self, 'instances' )
#   copy = @copies.make( [ 'books/emma.md' ] )   # books.book.instances.1
#   @copies.find( [ 'books/emma.md' ] )          # the same one
#   @copies.remove( copy )
#
# The copies are in a container under the definition, with the name the
# feature gives it, there only while there are copies. They're never
# saved. A copy behaves as if it stood in the definition's place: ^ in
# it means the copy, and going up from it lands on the definition's
# parent (Obj#up). A full path to the definition still means the
# definition, so that's what copies share.
#
# Making a copy runs nothing (no on_load) and announces no changes.
# Events that run a script wherever it's found (on_quit, on_error) run
# the definition's, not each copy's.
#

module Gloo
  module Core
    class Copies

      PARAMS = 'params'.freeze
      NAME_TAKEN_ERR = "Could not copy %s: it already has a child named '%s'.".freeze

      #
      # Set up the copies of a definition. word is the name of the
      # container they go in.
      #
      def initialize( engine, definition, word )
        @engine = engine
        @definition = definition
        @word = word
      end

      #
      # The copies there are now, oldest first. Not one that's been
      # removed but is still finishing a script.
      #
      def all
        can = container
        return [] unless can

        return can.children.reject { |copy| @engine.exec_env.leaving?( copy ) }
      end

      #
      # Make a copy of the definition as it is now. The values fill its
      # params, by position; any left over are ignored. Its name is a
      # number that's never used again while gloo runs, unless one is
      # given. Nil (and an error) if the definition has a child of its
      # own with the container's name.
      #
      def make( values = [], name: nil )
        can = container || add_container
        return nil unless can

        copy = nil
        @engine.without_sync do
          copy = @definition.copy( name || next_number )
          can.add_child( copy )
          fill_params( copy, values )
        end
        return copy
      end

      #
      # The copy whose params have these values (by position; one not
      # given has the definition's), or nil. It's the values they have
      # now, as text, that count. All blank never matches.
      #
      def find( values )
        wanted = param_values( @definition )
        wanted = wanted.each_with_index.map { |v, i| i < values.size ? values[ i ].to_s : v }
        return nil if wanted.all? { |v| v.strip.empty? }

        return all.find { |copy| param_values( copy ) == wanted }
      end

      #
      # Remove a copy: at once, or if one of its scripts is running, when
      # that has finished.
      #
      def remove( copy )
        @engine.exec_env.when_not_running( copy ) { take_out( copy ) }
      end


      private

      #
      # The container the copies are in, or nil if there are none.
      #
      def container
        return @definition.children.find { |c| c.holds_copies? && c.name == @word }
      end

      #
      # Add the container. Nil (and an error) if its name is taken.
      #
      def add_container
        if @definition.contains_child?( @word )
          @engine.err format( NAME_TAKEN_ERR, @definition.pn, @word )
          return nil
        end

        can = Gloo::Objs::Container.new( @engine )
        can.name = @word
        can.holds_copies = true
        @definition.add_child( can )
        return can
      end

      #
      # The next number for a copy of this definition. Kept by its path,
      # so reloading its file doesn't start again.
      #
      def next_number
        numbers = @engine.heap.copy_numbers
        key = "#{@definition.pn}.#{@word}".downcase
        numbers[ key ] = numbers.fetch( key, 0 ) + 1
        return numbers[ key ].to_s
      end

      #
      # Fill the copy's params, by position, each converted to its type.
      #
      def fill_params( copy, values )
        params( copy ).zip( values ).first( values.size ).each do |param, value|
          param.set_value( value )
        end
      end

      #
      # The params of a copy, or of the definition.
      #
      def params( obj )
        return obj.find_child( PARAMS )&.children || []
      end

      #
      # The values of the params, as text.
      #
      def param_values( obj )
        return params( obj ).map { |param| param.value.to_s }
      end

      #
      # Take the copy out of the heap, unless it's already gone (its
      # definition was unloaded, say).
      #
      def take_out( copy )
        return unless container&.children&.any? { |c| c.equal?( copy ) }

        @engine.heap.unload( copy )
      end

    end
  end
end
