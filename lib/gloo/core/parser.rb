# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# The Parser.
# Can parse single line commands or files.
#

module Gloo
  module Core
    class Parser

      #
      # Set up the parser.
      #
      def initialize( engine )
        @engine = engine
        @engine.log.debug 'parser intialized...'
      end

      #
      # Parse a command from the immediate execution context.
      #
      def parse_immediate( full_cmd )
        # Drop an inline trailing comment first, then break the
        # command into verb and params.
        full_cmd = strip_comment( full_cmd )
        return nil if full_cmd.strip.empty?

        # Parentheses only group: a trailing ( ... ) stays in the
        # command, as part of whatever comes before it.
        tokens = Gloo::Core::Tokens.new( full_cmd )
        dic = Gloo::Core::Dictionary.instance
        verb = dic.find_verb( tokens.verb )
        return verb.new( @engine, tokens ) if verb

        @engine.syntax_err Gloo::Core::NotFound.verb( tokens.verb )
        return nil
      end

      #
      # Remove an inline trailing comment: the first '#' that starts a
      # word (at the start of the command, or right after whitespace)
      # and is not inside a quoted string -- and everything after it.
      #
      # Left alone: a '#' inside single or double quotes (show 'a # b'),
      # a '#' glued to preceding text (a URL fragment like
      # http://x?id=1#frag), and a command with no such '#'. Object
      # declaration values in a .gloo file never reach here -- they're
      # split by LineSplitter, not the parser.
      #
      def strip_comment( full_cmd )
        quote = nil
        full_cmd.each_char.with_index do |ch, i|
          if quote
            quote = nil if ch == quote
          elsif Gloo::Core::Tokens::QUOTE_CHARS.include?( ch )
            quote = ch
          elsif ch == '#' && ( i.zero? || full_cmd[ i - 1 ] =~ /\s/ )
            return full_cmd[ 0...i ].rstrip
          end
        end
        return full_cmd
      end

      #
      # Parse a command and then run it if it parsed correctly.
      #
      def run( cmd )
        v = parse_immediate( cmd )
        Gloo::Exec::Runner.go( @engine, v ) if v
      end

    end
  end
end
