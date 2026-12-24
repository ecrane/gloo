# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Convert between a tree of Ruby data (a Hash, an Array, plain values,
# nested) and a tree of gloo objects, both ways. JSON, gloo-yaml and
# gloo-md all use it, so they map data the same way:
#
#   Hash          <-> a container: a child per key
#   Array         <-> an array: an item per element
#   plain value   <-> a plain child (untyped, or a string, as set up)
#
# Filling objects from data either creates children from the data
# (JSON, md) or fills only the children already there (YAML, where the
# script declares the shape). Going back to data, old data can be
# given: a value that hasn't changed keeps its old type, and one that
# has keeps it when its new text still fits (a number, a date, a
# boolean), so a file read and written again keeps its types.
#
require 'yaml'
require 'date'

module Gloo
  module Convert
    class DataTree

      UNTYPED = 'untyped'.freeze
      STRING = 'string'.freeze
      CONTAINER = 'container'.freeze
      ARRAY = 'array'.freeze
      MISMATCH_WARNING = "'%s' is %s here but %s in the data; it was left unchanged.".freeze
      VALUE_KEY_WARNING = "'%s' can't take the %s in the data (an array has no value, " \
        "and a value can't be a block or a list); it was left unchanged.".freeze

      #
      # Set up the converter. items says what a plain value becomes:
      # :untyped keeps its Ruby type (JSON); :string holds it as text
      # (md and YAML, the way they've always read values).
      #
      # value_key, when given (JSON's '_value'), is the key that holds
      # the value of an object that also has children: data_of writes
      # it, and fill reads it back as the object's value instead of
      # making a child.
      #
      def initialize( engine, items: :untyped, value_key: nil )
        @engine = engine
        @items = items
        @value_key = value_key
      end

      # ---------------------------------------------------------------------
      #    Data to objects
      # ---------------------------------------------------------------------

      #
      # Fill an object from data. A Hash fills its children by key; an
      # Array fills an array (its items replaced, announced once) or a
      # plain container (children named 0, 1, ...). With existing, only
      # children already there are filled, and a child whose shape
      # doesn't match the data (eg. a container for a plain value) is
      # warned about and left alone.
      #
      def fill( obj, data, existing: false )
        case data
        when ::Hash then fill_hash( obj, data, existing )
        when ::Array then fill_list( obj, data, existing )
        else set_plain( obj, data )
        end
      end

      # ---------------------------------------------------------------------
      #    Objects to data
      # ---------------------------------------------------------------------

      #
      # The data for an object: a Hash for a container (an empty one
      # too), an Array for an array, the value for anything else (an
      # object with children is a Hash). With old data (as read from
      # the file), each plain value keeps its old type, an unchanged
      # list comes back as it was, and keys with no child are kept, in
      # their place. With existing, a child whose shape doesn't match
      # the old data is warned about, and the old data kept.
      #
      def data_of( obj, old = nil, existing: false )
        # An alias is its own value (the path), not what it points to:
        # following it could loop.
        return list_data( obj, old, existing ) if obj.appends_children?
        return hash_data( obj, old, existing ) if obj.is_container? || obj.child_count.positive?

        return plain_data( obj, old )
      end

      # ---------------------------------------------------------------------
      #    Plain values
      # ---------------------------------------------------------------------

      #
      # The text for a plain value, as a string child holds it. YAML
      # reads a time with no zone as UTC, so times are shown in UTC
      # (eg. 2026-10-01 09:30:00 UTC) rather than converted to local
      # time.
      #
      def self.text_of( val )
        return val.utc.strftime( '%Y-%m-%d %H:%M:%S UTC' ) if val.is_a?( ::Time )

        return val.to_s
      end

      #
      # Is the value plain (not a Hash or an Array)?
      #
      def self.plain?( val )
        return !( val.is_a?( ::Hash ) || val.is_a?( ::Array ) )
      end

      #
      # The value to write for a changed value. If the old value was a
      # boolean, number, date or time, and the new text reads as the
      # same kind of value (and back as the same text), it's written as
      # that kind; otherwise as the text.
      #
      def self.typed_value( old, text )
        kind = value_kind( old )
        return text unless kind

        # Times are shown with a UTC suffix, which YAML spells Z.
        parsed = YAML.safe_load( text.to_s.sub( / UTC\z/, ' Z' ), permitted_classes: [ ::Date, ::Time ] )
        return text unless value_kind( parsed ) == kind
        # Text that YAML would trim or reinterpret (eg. '3 # note') stays text.
        return text unless without_zone( text_of( parsed ) ) == without_zone( text.to_s )

        return parsed
      rescue Psych::Exception
        return text
      end

      #
      # The kind of a value whose type is kept: :boolean, :number,
      # :date or :time. Nil for text and anything else.
      #
      def self.value_kind( val )
        case val
        when ::TrueClass, ::FalseClass then :boolean
        when ::Integer, ::Float then :number
        when ::Time then :time
        when ::Date then :date
        end
      end

      #
      # A time's text without a trailing UTC or Z zone, for comparing.
      #
      def self.without_zone( text )
        return text.sub( / (UTC|Z)\z/, '' )
      end

      private

      # ---------------------------------------------------------------------
      #    Filling
      # ---------------------------------------------------------------------

      #
      # Fill an object's children from a Hash, by key.
      #
      def fill_hash( obj, hash, existing )
        hash.each do |key, val|
          next fill_own_value( obj, val ) if @value_key && key.to_s == @value_key

          child = obj.find_child( key.to_s )
          next if child.nil? && existing

          child ||= add_child( obj, key.to_s, val )
          child = Gloo::Objs::Alias.resolve_alias( @engine, child )
          next unless fits?( child, val, existing )

          fill( child, val, existing: existing )
        end
      end

      #
      # The value_key's value: the object's own value. An array has no
      # value of its own, so it's warned about there.
      #
      def fill_own_value( obj, val )
        unless self.class.plain?( val ) && !obj.appends_children?
          @engine.warn format( VALUE_KEY_WARNING, obj.pn, @value_key )
          return
        end

        set_plain( obj, val )
      end

      #
      # Fill an object from an Array: an array's items are replaced; a
      # plain container's children are filled by position name.
      #
      def fill_list( obj, list, existing )
        return replace_items( obj, list ) if obj.appends_children?

        named = list.each_with_index.to_h { |val, i| [ i.to_s, val ] }
        fill_hash( obj, named, existing )
      end

      #
      # Replace an array's items with the list's, announced once.
      #
      def replace_items( array, list )
        array.changing_list do
          array.delete_children
          list.each do |val|
            item = add_child( array, array.child_count.to_s, val )
            fill( item, val ) if item
          end
        end
      end

      #
      # Add a child (or item) shaped for the data: a container for a
      # Hash, an array for an Array, a plain child for a plain value.
      #
      def add_child( parent, name, val )
        type = case val
               when ::Hash then CONTAINER
               when ::Array then ARRAY
               else plain_type
               end
        params = { :name => name, :type => type, :value => nil, :parent => parent }
        return @engine.factory.create( params )
      end

      #
      # Set a plain value, as untyped data or as text.
      #
      def set_plain( obj, val )
        obj.set_value( @items == :string ? self.class.text_of( val ) : val )
      end

      #
      # Does the child's shape fit the data? An array only takes a list.
      # Creating children, anything else takes anything (an object can
      # have a value and children). Filling only existing children, a
      # container takes only a Hash, and a plain child only a plain
      # value. A mismatch is warned about.
      #
      def fits?( child, val, existing )
        shape = shape_of( child )
        wanted = data_shape( val )
        return true if shape == wanted
        return true if !existing && shape != :list

        warn_mismatch( child, shape, wanted )
        return false
      end

      # ---------------------------------------------------------------------
      #    Data
      # ---------------------------------------------------------------------

      #
      # An array's data: its items' data, each matched with the old
      # list's element at the same position.
      #
      def list_data( obj, old, existing )
        old_list = old.is_a?( ::Array ) ? old : []
        return obj.children.each_with_index.map do |item, i|
          data_of( item, old_list[ i ], existing: existing )
        end
      end

      #
      # A container's data: the old Hash (keys with no child kept, in
      # their place), with each child's data put in. Copies made while
      # gloo runs (Copies) aren't part of it.
      #
      def hash_data( obj, old, existing )
        result = old.is_a?( ::Hash ) ? old.dup : {}
        result[ @value_key ] = obj.value if own_value?( obj )
        obj.children.each do |child|
          next if child.holds_copies?

          key = result.keys.find { |k| k.to_s == child.name } || child.name
          prior = result[ key ]
          if existing && result.key?( key ) && shape_of( resolved( child ) ) != data_shape( prior )
            warn_mismatch( child, shape_of( resolved( child ) ), data_shape( prior ) )
            next
          end

          result[ key ] = data_of( child, prior, existing: existing )
        end
        return result
      end

      #
      # A plain value's data: with no old value, the value itself; if it
      # reads the same as the old one, the old one (its type kept);
      # otherwise the new value, in the old one's type if it fits.
      #
      def plain_data( obj, old )
        value = obj.value
        return value if old.nil? || !self.class.plain?( old )
        return old if self.class.text_of( old ) == value.to_s

        return self.class.typed_value( old, value.to_s )
      end

      #
      # Is the object's own value written under the value_key? Only when
      # there's a key, and the object has both children and a value.
      #
      def own_value?( obj )
        return false unless @value_key && obj.child_count.positive?

        value = obj.value
        return !( value.nil? || ( value.is_a?( ::String ) && value.empty? ) )
      end

      # ---------------------------------------------------------------------
      #    Shapes
      # ---------------------------------------------------------------------

      #
      # The type a plain value becomes.
      #
      def plain_type
        return @items == :string ? STRING : UNTYPED
      end

      #
      # An object's shape: :list (an array), :hash (a container) or
      # :plain.
      #
      def shape_of( obj )
        return :list if obj.appends_children?
        return :hash if obj.is_container?

        return :plain
      end

      #
      # The data's shape: :list, :hash or :plain.
      #
      def data_shape( val )
        return :list if val.is_a?( ::Array )
        return :hash if val.is_a?( ::Hash )

        return :plain
      end

      #
      # The object through an alias.
      #
      def resolved( obj )
        return Gloo::Objs::Alias.resolve_alias( @engine, obj )
      end

      #
      # Warn about a child whose shape doesn't match the data.
      #
      def warn_mismatch( child, shape, wanted )
        names = { :list => 'a list', :hash => 'a block of values', :plain => 'a plain value' }
        @engine.warn format( MISMATCH_WARNING, child.pn, names[ shape ], names[ wanted ] )
      end

    end
  end
end
