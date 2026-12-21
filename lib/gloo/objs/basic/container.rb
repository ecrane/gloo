# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# An object that contains a collection of other objects.
#

module Gloo
  module Objs
    class Container < Gloo::Core::Obj

      KEYWORD = 'container'.freeze
      KEYWORD_SHORT = 'can'.freeze
      MISSING_INDEX_MSG = 'Missing index!'.freeze
      MISSING_NAME_MSG = 'Missing child name!'.freeze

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

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + %w[count delete_children child_exists show_key_value_table
                          child_value_at child_path_at random_child_value random_child_path
                          join sort reverse unique remove_at index_of includes?]
      end

      #
      # Count the number of children in the container.
      #
      def msg_count
        i = child_count
        @engine.heap.it.set_to i
        return i
      end

      #
      # Delete all children in the container.
      #
      def msg_delete_children
        changing_list { self.delete_children }
      end

      #
      # Show the given table data.
      #
      def msg_show_key_value_table
        data = self.children.map { |o| [ o.name, o.value ] }

        @engine.platform.table.show [], data
      end

      # 
      # Check to see if there is a child with the given name.
      # 
      def msg_child_exists
        unless @params&.token_count&.positive?
          @engine.syntax_err MISSING_NAME_MSG
          return put_it( false )
        end

        expr = Gloo::Expr::Expression.new( @engine, @params.tokens )
        data = expr.evaluate
        return put_it( false ) if data.nil?

        val = self.contains_child?( data )
        @engine.heap.it.set_to val
        return val
      end

      #
      # Get the value of the child at the given 0-based index.
      #
      def msg_child_value_at
        child = child_at_param
        return child if child == false

        return put_child_value( child )
      end

      #
      # Get the path of the child at the given 0-based index.
      #
      def msg_child_path_at
        child = child_at_param
        return child if child == false

        return put_it( child.pn )
      end

      #
      # Get the value of a random child.
      #
      def msg_random_child_value
        child = random_child
        return child if child == false

        return put_child_value( child )
      end

      #
      # Get the path of a random child.
      #
      def msg_random_child_path
        child = random_child
        return child if child == false

        return put_it( child.pn )
      end

      # ---------------------------------------------------------------------
      #    List Messages
      # ---------------------------------------------------------------------

      #
      # Join the children's values into one string, with the delimiter
      # between them. It will have the string.
      #
      def msg_join
        return false unless params_given?( 1 )

        delim, ok = param_value( 0 )
        return false unless ok

        return put_it( children.map { |c| child_value( c ).to_s }.join( delim.to_s ) )
      end

      #
      # Sort the children by value, smallest first; with a parameter,
      # by the value of that child of each (records). Numbers (and text
      # that is a number) sort as numbers, before everything else, which
      # sorts as text, ignoring case. Equal ones keep their order.
      #
      def msg_sort
        field = nil
        if @params&.token_count&.positive?
          field, ok = param_value( 0 )
          return false unless ok
        end

        sorted = children.each_with_index.sort_by do |c, i|
          [ sort_key( field ? field_value( c, field ) : child_value( c ) ), i ]
        end
        changing_list { reorder_children( sorted.map( &:first ) ) }
        return put_it( true )
      end

      #
      # Reverse the order of the children.
      #
      def msg_reverse
        changing_list { reorder_children( children.reverse ) }
        return put_it( true )
      end

      #
      # Remove children whose value repeats one before it, keeping the
      # first of each. Values match exactly, as text. It will have the
      # number removed.
      #
      def msg_unique
        seen = {}
        repeats = children.select do |c|
          key = child_value( c ).to_s
          next true if seen.key?( key )

          seen[ key ] = true
          false
        end
        changing_list { repeats.each { |c| drop_child( c ) } }
        return put_it( repeats.size )
      end

      #
      # Remove the child at a position (negative ones count from the
      # end). It will have the removed child's value.
      #
      def msg_remove_at
        child = child_at_param
        return child if child == false

        value = child_value( child )
        changing_list { drop_child( child ) }
        return put_it( value )
      end

      #
      # The position of the first child with the value (matched exactly,
      # as text). It will have the position, or false if none has it.
      #
      def msg_index_of
        return false unless params_given?( 1 )

        data, ok = param_value( 0 )
        return false unless ok

        index = children.index { |c| child_value( c ).to_s == data.to_s }
        return put_it( index.nil? ? false : index )
      end

      #
      # Does any child have the value (matched exactly, as text)?
      #
      def msg_includes?
        return false unless params_given?( 1 )

        data, ok = param_value( 0 )
        return false unless ok

        return put_it( children.any? { |c| child_value( c ).to_s == data.to_s } )
      end

      # ---------------------------------------------------------------------
      #    List Helpers
      # ---------------------------------------------------------------------

      #
      # Make a change to the list of children. A container doesn't
      # announce it; an array does (once).
      #
      def changing_list
        yield
      end

      #
      # Put the children in a new order (the same children).
      #
      def reorder_children( list )
        children.replace( list )
      end

      #
      # Remove a child: it leaves the heap.
      #
      def drop_child( child )
        child.leaving_heap
        remove_child( child )
      end

      #
      # A child's value, through an alias.
      #
      def child_value( child )
        return Gloo::Objs::Alias.resolve_alias( @engine, child )&.value
      end

      #
      # The value of a child's child (a record's field), or nil.
      #
      def field_value( child, field )
        record = Gloo::Objs::Alias.resolve_alias( @engine, child )
        return record&.find_child_value( field.to_s )
      end

      #
      # How a value sorts: numbers first, by number; then text,
      # ignoring case.
      #
      def sort_key( value )
        return [ 0, value ] if value.is_a?( Numeric )

        text = value.to_s
        return [ 0, text.to_f ] if text.strip.match?( /\A-?\d+(\.\d+)?\z/ )

        return [ 1, text.downcase ]
      end

      # ---------------------------------------------------------------------
      #    Child Access Helpers
      # ---------------------------------------------------------------------

      #
      # Find the child at the index given as the message parameter.
      # Reports the problem, puts false into it, and returns false
      # if there is no index or no child at that index.
      #
      def child_at_param
        unless @params&.token_count&.positive?
          @engine.syntax_err MISSING_INDEX_MSG
          return put_it( false )
        end

        expr = Gloo::Expr::Expression.new( @engine, @params.tokens )
        data = expr.evaluate
        index = Container.to_index( data )
        if index.nil?
          @engine.err "Index '#{data}' is not a number!"
          return put_it( false )
        end

        index += child_count if index.negative?
        if index.negative? || index >= child_count
          @engine.err "Index #{data} is out of range (#{range_text})!"
          return put_it( false )
        end

        return children[ index ]
      end

      #
      # The positions there are, for an out-of-range error.
      #
      def range_text
        return 'it is empty' if child_count.zero?

        return "0 to #{child_count - 1}, or -1 to -#{child_count}"
      end

      #
      # Get a whole number index from an evaluated parameter.
      # Returns nil if it isn't one.
      #
      def self.to_index( data )
        return data if data.is_a?( ::Integer )
        return data.strip.to_i if data.is_a?( ::String ) && data.strip.match?( /\A-?\d+\z/ )

        return nil
      end

      #
      # Pick a random child.
      # Reports the problem, puts false into it, and returns false
      # if the container is empty.
      #
      def random_child
        if child_count.zero?
          @engine.err "Container '#{pn}' is empty!"
          return put_it( false )
        end

        return children.sample
      end

      #
      # Put the value of the child into it.
      # A container child has no value of its own; use its path instead.
      #
      def put_child_value( child )
        child = Gloo::Objs::Alias.resolve_alias( @engine, child )
        if child.is_container?
          @engine.err "Child '#{child.pn}' is a container, not a value! Use its path instead."
          return put_it( false )
        end

        return put_it( child.value )
      end

      #
      # Put the value into it and return it.
      #
      def put_it( val )
        @engine.heap.it.set_to val
        return val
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
          :description => 'A container of other objects. A container is ' \
            'similar to a folder in a file system. It can contain any ' \
            'number of objects including other containers. The ' \
            'container structure provides direct access to any object ' \
            'within it through the object.object.object path-name structure. ' \
            'A container can also have a value of its own (shelf [can] : Fiction); ' \
            'show and blank? look at that value, not the children. Use list ' \
            'to see the children.',
          :children => [
            'None by default — but any container can have any number of objects added to it, at runtime.'
          ],
          :messages => [
            'count — Count the number of children objects in the container. The result is put in it.',
            'delete_children — Delete all children objects from the container.',
            'show_key_value_table — Show a table with key (name) and values for all children in the container.',
            'child_exists ({name}) — Check to see if there is a child with the given name. A parameter is required. It will have a boolean.',
            'child_value_at ({index}) — Get the value of the child at position {index}. Positions are 0-based and in the order the children were added, so after split_list, index 0 is the child named 1; a negative position counts from the end (-1 is the last). A parameter is required. It will have the value; an out-of-range or non-numeric index, or a child that is a container, is an error, and it will have false.',
            'child_path_at ({index}) — Get the path (from root) of the child at position {index}, 0-based (negative from the end). Works for any child, including a container; put it into an alias (put it into ptr*) to reach the child and its fields. A parameter is required. It will have the path; an out-of-range or non-numeric index is an error, and it will have false.',
            'random_child_value — Get the value of a randomly chosen child. It will have the value; an empty container, or picking a child that is a container, is an error, and it will have false.',
            'random_child_path — Get the path (from root) of a randomly chosen child. It will have the path; an empty container is an error, and it will have false.',
            'join ({delim}) — Join the children\'s values into one string, in order, with {delim} between them. It will have the string.',
            'sort ({child}) — Sort the children by value, smallest first: numbers (and text that is a number) as numbers, before everything else, which sorts as text ignoring case. With {child}, sort records by the value of that child of each (sort (\'name\')). Equal ones keep their order. Names travel with the children. It will be true.',
            'reverse — Reverse the order of the children. It will be true.',
            'unique — Remove each child whose value repeats one before it (matched exactly, as text), keeping the first. It will have the number removed.',
            'remove_at ({index}) — Remove the child at a position (negative from the end). It will have the removed child\'s value; an out-of-range index is an error, and it will have false.',
            'index_of ({value}) — Find the position of the first child with the value (matched exactly, as text). It will have the position, or false if no child has it.',
            'includes? ({value}) — Check whether any child has the value (matched exactly, as text); use with check: check list for includes? (\'red\'). It will have a boolean.'
          ],
          :notes => 'A sort or reverse changes the order the children are ' \
            'saved in. ' \
            'The random_child messages pick with replacement: two ' \
            'calls can pick the same child. For distinct picks, pick a ' \
            'random index with an integer\'s randomize message, keep the ' \
            'indexes already used as children of another container, and ' \
            'check it with child_exists before using child_path_at.',
          :examples => <<~EXAMPLES.strip
            can [can] :
              data [can] :
                1 : one
                2 : two
                3 : three
              on_load [script] :
                tell can.data to show_key_value_table

            #
            # Reach a container child's fields through an alias.
            #
            books [can] :
              list [can] :
                a [can] :
                  title [string] : Walden
                b [can] :
                  title [string] : Emma
              ptr [alias] :
              on_load [script] :
                tell books.list to child_path_at (1)
                put it into books.ptr*
                show books.ptr.title
          EXAMPLES
        }
      end

    end
  end
end
