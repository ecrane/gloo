# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Split a line inside an array (an item) into its type and value.
# An item has no name, so the line reads differently from a
# declaration elsewhere:
#
#   red                  a bare item: untyped, the whole line its value
#   "[x] done"           a quoted item: the text inside the quotes
#   [int] : 3            a typed item (also [can] : with lines under it)
#   : red                an untyped item, written as a declaration
#
# A '[' starts a type only when the brackets hold a single word
# (letters, digits and _): anything else starting with '[' (eg. a
# [[link]]) is part of a bare item's value.
#
module Gloo
  module Persist
    class ItemSplitter

      UNTYPED = 'untyped'.freeze
      TYPE_START = /\A\[[ \t]*\w+[ \t]*\]/.freeze
      QUOTES = [ '"', "'" ].freeze

      # How the item was written: :bare, :quoted or :typed.
      attr_reader :style

      # The exact text after the type bracket (typed items only); for
      # a bare or quoted item, the whole item as written.
      attr_reader :raw_tail

      #
      # Set up the splitter for one line (continuations joined).
      #
      def initialize( line, tabs )
        @line = line
        @tabs = tabs
      end

      #
      # Split the line: returns the type and the value.
      #
      def split
        text = @line.lstrip.chomp
        return split_typed if text.match?( TYPE_START ) || text.start_with?( ':' )
        return split_quoted( text ) if quoted?( text )

        @style = :bare
        @raw_tail = text
        return UNTYPED, text.strip
      end

      #
      # Is the text a quoted value: the same quote at both ends?
      #
      def self.quoted?( text )
        return text.length >= 2 && QUOTES.include?( text[ 0 ] ) && text[ -1 ] == text[ 0 ]
      end

      private

      #
      # Is the trimmed text a quoted value?
      #
      def quoted?( text )
        return ItemSplitter.quoted?( text.rstrip )
      end

      #
      # A quoted item: the text inside the quotes, exactly.
      #
      def split_quoted( text )
        @style = :quoted
        @raw_tail = text
        return UNTYPED, text.rstrip[ 1..-2 ]
      end

      #
      # A typed item: read like a declaration with no name.
      #
      def split_typed
        @style = :typed
        splitter = LineSplitter.new( @line, @tabs )
        _name, type, value = splitter.split
        @raw_tail = splitter.raw_tail
        return type, value
      end

    end
  end
end
