# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# An array: a container whose items have no names of their own.
# An item is reached by its position, counting from 0; a negative
# position counts from the end (-1 is the last item). An item can be
# any type: a plain value, a [can] holding a record, or another array.
#
# Each item's name is kept as its current position, so paths
# (color.0), aliases and anything else that reads a name work as they
# do for a container's children.
#
require_relative 'container'

module Gloo
  module Objs
    class Array < Container

      KEYWORD = 'array'.freeze
      KEYWORD_SHORT = 'arr'.freeze
      NO_VALUE_ERR = "An array has no value of its own, only items; " \
        "put a value into one of its items (eg. %s.0).".freeze
      POSITION = /\A-?\d+\z/.freeze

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
      # Set up the array.
      #
      def initialize( engine )
        super
        @batching = 0
      end

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + %w[add add_new insert_at]
      end

      #
      # Add an untyped item at the end, with the value (which keeps its
      # type). It will have the new item's path.
      #
      def msg_add
        return false unless params_given?( 1 )

        value, ok = param_value( 0 )
        return false unless ok

        item = nil
        changing_list { item = new_item( Gloo::Core::Factory::UNTYPED, value ) }
        return put_it( item.pn )
      end

      #
      # Add an empty item of a type at the end (eg. 'can' for a record).
      # It will have the new item's path.
      #
      def msg_add_new
        return false unless params_given?( 1 )

        type, ok = param_value( 0 )
        return false unless ok

        item = nil
        changing_list { item = new_item( type.to_s, nil ) }
        return put_it( item ? item.pn : false )
      end

      #
      # Insert an untyped item with the value before a position
      # (negative ones count from the end; count adds it at the end).
      # It will have the new item's path.
      #
      def msg_insert_at
        return false unless params_given?( 2 )

        data, ok = param_value( 0 )
        return false unless ok

        value, ok = param_value( 1 )
        return false unless ok

        index = insert_index( data )
        return put_it( false ) if index.nil?

        item = nil
        changing_list do
          item = new_item( Gloo::Core::Factory::UNTYPED, value )
          reorder_children( children.take( index ) + [ item ] + children[ index...-1 ] )
        end
        return put_it( item.pn )
      end

      # ---------------------------------------------------------------------
      #    Value
      # ---------------------------------------------------------------------

      #
      # An array has no value of its own. Setting a blank one (as
      # creating it does) is fine; anything else is an error.
      #
      def set_value( new_value )
        return if new_value.nil? || new_value.to_s.strip.empty?

        @engine.err format( NO_VALUE_ERR, pn )
      end

      # ---------------------------------------------------------------------
      #    Items
      # ---------------------------------------------------------------------

      #
      # A new item goes on the end; its name is its position.
      # Creating an object in an array always adds one, whatever name
      # it was given.
      #
      def appends_children?
        return true
      end

      #
      # Add an item at the end.
      #
      def add_child( obj )
        super
        renumber
        list_changed
      end

      #
      # Remove an item; the ones after it move up.
      #
      def remove_child( obj )
        super
        renumber
        list_changed
      end

      #
      # Make a change to the list of items, announced once when it's
      # done (however many items it adds, removes or moves). Nests.
      #
      def changing_list
        @batching += 1
        changed_before = @list_changed
        @list_changed = false
        yield
      ensure
        @batching -= 1
        changed = @list_changed
        @list_changed = changed_before || changed
        announce_list if @batching.zero? && changed
      end

      #
      # Put the items in a new order (the same items).
      #
      def reorder_children( list )
        super
        renumber
        list_changed
      end

      #
      # Is there an item at the position (a number, as text)?
      #
      def contains_child?( name )
        return !index_of_position( name ).nil?
      end

      #
      # The item at the position (a number, as text; negative counts
      # from the end), or nil. Anything else isn't an item.
      #
      def find_child( name )
        name = name.to_s
        name = name[ 0..-2 ] if name.end_with?( Gloo::Objs::Alias::ALIAS_REFERENCE )
        index = index_of_position( name )
        return index ? children[ index ] : nil
      end

      #
      # The index of the item at the position, or nil.
      #
      def child_index( name )
        return index_of_position( name )
      end

      #
      # The index (0 up) for a position, negative ones counted from the
      # end, or nil if it isn't a number or is out of range.
      #
      def index_of_position( name )
        text = name.to_s.strip
        return nil unless POSITION.match?( text )

        index = text.to_i
        index += child_count if index.negative?
        return nil if index.negative? || index >= child_count

        return index
      end

      private

      #
      # Give each item its position as its name.
      #
      def renumber
        children.each_with_index { |item, i| item.name = i.to_s }
      end

      #
      # The list of items changed: announce it, or note it for the end
      # of the change being made.
      #
      def list_changed
        if @batching.positive?
          @list_changed = true
        else
          announce_list
        end
      end

      #
      # Tell the running app the array's list of items changed.
      #
      def announce_list
        @list_changed = false
        @engine.value_changed( self )
      end

      #
      # A new item at the end, of a type, with a value.
      #
      def new_item( type, value )
        params = { :name => child_count.to_s, :type => type, :value => value, :parent => self }
        return @engine.factory.create( params )
      end

      #
      # The index to insert before, for a position: 0 to count
      # (negatives count from the end). Reports one out of range.
      #
      def insert_index( data )
        index = Container.to_index( data )
        if index.nil?
          @engine.err "Index '#{data}' is not a number!"
          return nil
        end

        index += child_count if index.negative?
        return index if index.between?( 0, child_count )

        @engine.err "Index #{data} is out of range (0 to #{child_count}, or -1 to -#{child_count})!"
        return nil
      end

      public

      # ---------------------------------------------------------------------
      #    Help
      # ---------------------------------------------------------------------

      #
      # Get the object's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'A list of items, reached by position. Like a ' \
            'container, but its items have no names of their own: the ' \
            'first is 0, the next 1, and so on, and a negative position ' \
            'counts from the end (-1 is the last item). An item can be ' \
            'any type: a plain value, a container holding a record, or ' \
            'another array. An array has no value of its own.',
          :children => [
            'Its items. In a file, each item is a line under the array: ' \
            'a bare line is an untyped item whose value is the whole line; ' \
            '[type] : value is a typed item; [can] : or [array] : with ' \
            'lines under it is a record or a list; a quoted line is an ' \
            'item whose value is the text inside the quotes.'
          ],
          :messages => [
            'count — Count the items. The result is put in it.',
            'delete_children — Remove all the items.',
            'child_exists ({position}) — Check whether there is an item at a position (negative ones count from the end). It will have a boolean.',
            'show_key_value_table — Show a table of each item\'s position and value.',
            'child_value_at ({index}) — Get the value of the item at an index, as for a container. It will have the value.',
            'child_path_at ({index}) — Get the path of the item at an index, as for a container. It will have the path.',
            'random_child_value — Get the value of a randomly chosen item. It will have the value.',
            'random_child_path — Get the path of a randomly chosen item. It will have the path.',
            'add ({value}) — Add an untyped item at the end with the value (which keeps its type: add (3) is a number). It will have the new item\'s path.',
            'add_new ({type}) — Add an empty item of a type at the end, eg. add_new (\'can\') for a record to fill in. It will have the new item\'s path.',
            'insert_at ({index} {value}) — Insert an untyped item with the value before a position (negative from the end; the count adds it at the end). It will have the new item\'s path; an out-of-range index is an error, and it will have false.',
            'join ({delim}) — Join the items\' values into one string, as for a container. It will have the string.',
            'sort ({child}) — Sort the items, as for a container. It will be true.',
            'reverse — Reverse the order of the items. It will be true.',
            'unique — Remove repeated values, keeping the first, as for a container. It will have the number removed.',
            'remove_at ({index}) — Remove the item at a position (negative from the end). It will have its value.',
            'index_of ({value}) — Find the position of the first item with the value, or false. It will have the position.',
            'includes? ({value}) — Check whether any item has the value. It will have a boolean.'
          ],
          :notes => 'A [ starts a type only when the brackets hold a single ' \
            'word ([int], [can]); anything else starting with [ is part of ' \
            'the value, so [[a link]] needs no quotes. Quote a value that ' \
            'starts with a single-word bracket ("[x] done"), a quote, a # or ' \
            'a :, or has spaces at either end; a save adds the quotes ' \
            'itself. Positions shift when items are removed: after removing ' \
            'item 0, the old item 1 is item 0, and an alias to a position ' \
            'follows the position, not the item. Creating an object in an ' \
            'array adds an item at the end, whatever name it is given. ' \
            'split_list into an array replaces its items (one per part); ' \
            'join puts them back together. Changes to the list of items ' \
            '(adding, removing, sorting) are announced to the running app ' \
            'once per message.',
          :examples => <<~EXAMPLES.strip
            book [can] :
              color [array] :
                red
                light blue
                [int] : 3
              author [array] :
                [[Mark G. Graff]]
                [[Kenneth R. van Wyk]]
              people [arr] :
                [can] :
                  name : Ann
              on_load [script] :
                show book.color.0
                show book.color.-1
                put 'teal' into book.color.1
                show book.people.0.name
          EXAMPLES
        }
      end

    end
  end
end
