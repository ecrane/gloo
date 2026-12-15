# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# An ordered list of tokens.
# The list of tokens makes up a command.
#

module Gloo
  module Core
    class Tokens

      # Keywords that open an inline function call, eg. invoke( ... )
      # or ~>( ... ). Kept here since Tokens is where they get
      # recognized as a single bounded token; Parser#split_params
      # reuses this same list to avoid mistaking a trailing call for
      # its unrelated trailing-optional-param convention.
      CALL_OPENERS = %w[invoke ~>].freeze

      QUOTE_CHARS = [ '"', "'" ].freeze

      UNCLOSED_QUOTE_ERR = 'Unclosed quote.'.freeze
      UNCLOSED_PAREN_ERR = 'Unclosed parenthesis.'.freeze
      UNMATCHED_PAREN_ERR = "Unmatched ')'.".freeze

      attr_reader :cmd, :tokens

      # ---------------------------------------------------------------------
      #    Constructor
      # ---------------------------------------------------------------------

      #
      # Set up the tokens.
      # The command string is parsed into tokens during creation.
      #
      def initialize( cmd_string )
        @cmd = cmd_string
        @tokens = []
        tokenize @cmd
      end

      # ---------------------------------------------------------------------
      #    Public functions
      # ---------------------------------------------------------------------

      #
      # A syntax problem in the command (an unclosed quote, parentheses
      # that don't match, or a path starting with a malformed ^[type]),
      # or nil. The tokens are still the best guess: an unclosed quote
      # runs to the end of the line. Quotes are read the same way
      # tokenize reads them.
      #
      def syntax_problem
        quote = nil
        depth = 0
        escaped = false
        @cmd.each_char do |ch|
          if quote
            if escaped
              escaped = false
            elsif ch == '\\'
              escaped = true
            elsif ch == quote
              quote = nil
            end
          elsif QUOTE_CHARS.include?( ch )
            quote = ch
          elsif ch == '('
            depth += 1
          elsif ch == ')'
            depth -= 1
            return UNMATCHED_PAREN_ERR if depth.negative?
          end
        end
        return UNCLOSED_QUOTE_ERR if quote
        return UNCLOSED_PAREN_ERR if depth.positive?

        return malformed_nearest_problem
      end

      #
      # A path in the command that starts with a malformed ^[type]
      # (^[can with no ], ^[]), as a syntax problem, or nil. Quoted
      # text isn't a path.
      #
      def malformed_nearest_problem
        @tokens.each do |t|
          next if QUOTE_CHARS.include?( t[ 0 ] )

          first = t.split( '.' ).first.to_s
          return format( Here::BAD_NEAREST_ERR, first ) if Here.malformed_nearest?( first )
        end
        return nil
      end

      #
      # Get the number of tokens
      #
      def token_count
        return @tokens.size
      end

      #
      # Get the verb (the first word)
      #
      def verb
        return first
      end

      #
      # Get all tokens except the first.
      #
      def params
        return @tokens[ 1..-1 ]
      end

      #
      # Get the first token.
      #
      def first
        return @tokens.first if @tokens
      end

      #
      # Get the last token.
      #
      def last
        return @tokens.last if @tokens
      end

      #
      # Get the second token.
      #
      def second
        return @tokens[ 1 ] if @tokens&.size&.positive?
      end

      #
      # Get the token at the the requested index.
      #
      def at( index )
        return @tokens[ index ] if @tokens && @tokens.size >= index
      end

      #
      # Get the index of the given token. token may also be an array
      # of candidate keywords -- e.g. [ 'then', 'do' ] -- in which
      # case the index of whichever one occurs earliest in the token
      # stream wins (not just whichever is present). This lets a
      # caller treat several spellings of the same separator as
      # interchangeable while still keying the split on the first one
      # actually used (see If/Unless's 'then'/'do').
      #
      def index_of( token )
        return nil unless @tokens

        return Array( token ).filter_map { |t| @tokens.find_index { |o| o.casecmp( t ).zero? } }.min
      end

      #
      # Get the list of tokens after the given token
      #
      def tokens_after( token )
        i = index_of token
        return @tokens[ i + 1..-1 ] if i && @tokens && @tokens.size > ( i + 1 )

        return nil
      end

      #
      # Get the expression after the given token
      #
      def expr_after( token, break_token = nil )
        str = +''  # +'' : a string that can be added to
        token_list = tokens_after( token )
        return str if token_list.nil?

        token_list.each do |t|
          str << ' ' unless str.empty?
          break if t == break_token
          str << t.to_s
        end
        return str
      end

      #
      # The command's own text after the given token, as it was written
      # (spaces and quotes kept), trimmed; nil if the token isn't there
      # or nothing follows it. Read from the original command, so it's
      # what was typed even after a path argument was worked out (see
      # with_tokens_replaced).
      #
      def text_after( token )
        return nil unless @cmd

        original = Tokens.new( @cmd )
        i = original.index_of( token )
        return nil unless i

        # Each token is the command's text as written, in order: find
        # each in turn, up to and including the one we're after.
        pos = 0
        original.tokens[ 0..i ].each do |t|
          found = @cmd.index( t, pos )
          return nil unless found

          pos = found + t.length
        end

        text = @cmd[ pos..].strip
        return text.empty? ? nil : text
      end

      #
      # Get the item after a given token.
      #
      def after_token( token )
        i = index_of token
        return @tokens[ i + 1 ] if i && @tokens && @tokens.size > ( i + 1 )

        return nil
      end

      #
      # A copy of these tokens with one more token added at the end,
      # taken as is (not split on spaces or quotes). The original is
      # left alone.
      #
      def with_token( token )
        copy = dup
        copy.append_token token
        return copy
      end

      #
      # A copy of these tokens with the tokens from first to last
      # (indexes, inclusive) replaced by one token.
      #
      def with_tokens_replaced( first, last, token )
        copy = dup
        copy.replace_tokens( first, last, token )
        return copy
      end

      #
      # Get the item after a given token.
      #
      def before_token( token )
        i = index_of token
        return @tokens[ 0..i - 1 ] if i && @tokens && @tokens.size >= i

        return nil
      end

      protected

      #
      # Add a token at the end, in a new list (see with_token).
      #
      def append_token( token )
        @tokens += [ token ]
      end

      #
      # Replace the tokens from first to last with one token, in a new
      # list (see with_tokens_replaced).
      #
      def replace_tokens( first, last, token )
        @tokens = @tokens[ 0...first ] + [ token ] + @tokens[ last + 1..-1 ]
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Create a list of token from the given string.
      #
      # An inline call (invoke( ... ) / ~>( ... )) is checked for
      # first since it needs to be quote-aware in its own right (a
      # call's args can include a quoted string) - see
      # find_call_range. Otherwise the first quoted run (whichever
      # quote char opens first) becomes one token, and the rest is
      # split on spaces.
      #
      def tokenize( str )
        range = find_call_range( str )
        if range
          tokenize( str[ 0...range.first ] ) if range.first.positive?
          @tokens << str[ range ]
          tokenize( str[ range.last + 1..-1 ] ) if range.last + 1 < str.length
          return
        end

        qi, qc = first_quote( str )
        if qi
          close = closing_quote( str, qi, qc )
          tokenize( str[ 0...qi ] ) if qi.positive?
          @tokens << str[ qi..close ]
          tokenize( str[ close + 1..-1 ] ) if close + 1 < str.length
        else
          str.strip.split( ' ' ).each { |t| @tokens << t }
        end
      end

      #
      # Find the first quote character in the string, of either kind
      # -- returns [index, char], or [nil, nil] if there is none. The
      # kind that opens first wins, so a " inside a '...' literal (and
      # vice versa) is treated as ordinary content.
      #
      def first_quote( str )
        found = nil
        QUOTE_CHARS.each do |q|
          i = str.index( q )
          found = [ i, q ] if i && ( found.nil? || i < found[ 0 ] )
        end
        return found || [ nil, nil ]
      end

      #
      # Index of the quote that closes the one opened at open_index.
      # A backslash-escaped quote (\" or \') does not close the
      # string. Returns str.length if it is never closed.
      #
      def closing_quote( str, open_index, quote_char )
        i = open_index + 1
        while i < str.length
          ch = str[ i ]
          return i if ch == quote_char

          i += 1
          i += 1 if ch == '\\'
        end
        return str.length
      end

      #
      # Find the char range of the first top-level (not inside a
      # quoted string) invoke(...)/~>(...) call in str. Returns nil
      # if there isn't one, or it's never properly closed.
      #
      def find_call_range( str )
        i = 0
        while i < str.length
          ch = str[ i ]

          if QUOTE_CHARS.include?( ch )
            close = str.index( ch, i + 1 )
            return nil unless close

            i = close + 1
            next
          end

          CALL_OPENERS.each do |kw|
            opener = "#{kw}("
            next unless str[ i, opener.length ] == opener
            next unless i.zero? || str[ i - 1 ] =~ /\s/

            close = find_matching_close_paren( str, i + opener.length - 1 )
            return ( i..close ) if close
          end

          i += 1
        end
        return nil
      end

      #
      # Given the index of an open paren, find the index of its
      # balancing close paren - skipping over quoted substrings so
      # a stray paren character inside a quoted arg doesn't throw
      # off the depth count. Returns nil if it's never closed.
      #
      def find_matching_close_paren( str, open_index )
        depth = 0
        i = open_index
        while i < str.length
          ch = str[ i ]
          if QUOTE_CHARS.include?( ch )
            close = str.index( ch, i + 1 )
            return nil unless close

            i = close + 1
            next
          elsif ch == '('
            depth += 1
          elsif ch == ')'
            depth -= 1
            return i if depth.zero?
          end
          i += 1
        end
        return nil
      end

    end
  end
end
