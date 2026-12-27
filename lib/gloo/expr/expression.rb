# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# An Expression that can be evaluated.
#

module Gloo
  module Expr
    class Expression

      DIVIDE_BY_ZERO_ERR = 'Division by zero.'.freeze
      EMPTY_GROUP_ERR = 'Empty parentheses.'.freeze
      OPEN_PAREN = '('.freeze
      CLOSE_PAREN = ')'.freeze

      # A side that's been worked out, so it isn't worked out again.
      Known = Struct.new( :value )

      # ---------------------------------------------------------------------
      #    Constructor
      # ---------------------------------------------------------------------

      #
      # Create the expression from a list of tokens.
      #
      def initialize( engine, tokens )
        @engine = engine
        @tokens = tokens
        @symbols = []
        @left = nil
        @right = nil
        @op = nil
      end

      # ---------------------------------------------------------------------
      #    Evaluate Expression
      # ---------------------------------------------------------------------

      #
      # Evaluate the expression and return the value.
      #
      def evaluate
        identify_tokens
        return work_out( @symbols )
      end

      #
      # Work out the symbols, left to right. The logical words are the
      # exception: the right side of and / or, and what not turns
      # around, runs to the next and / or.
      #
      def work_out( symbols )
        errors_before = error_count
        i = 0
        while i < symbols.length
          sym = symbols[ i ]
          if logical?( sym )
            # A left side with an error has no answer to go on with.
            return nil if error_count > errors_before

            i = perform_logical( symbols, i )
          elsif sym.is_a? OpNot
            i = perform_not( symbols, i )
          else
            take_symbol( sym )
            i += 1
          end
        end
        missing_value( @op ) if @op

        return evaluate_sym( @left )
      end

      #
      # Split grouping parentheses off the tokens, so each is a token
      # of its own: '(3' and '4)' become '(' '3' and '4' ')'. Quoted
      # text and inline calls (invoke( ... )) are left whole.
      #
      def self.split_parens( tokens )
        return tokens.flat_map do |t|
          next [ t ] unless t.is_a?( String )
          next [ t ] if Gloo::Core::Tokens::QUOTE_CHARS.include?( t[ 0 ] )
          next [ t ] if Gloo::Expr::Call.call?( t )

          split_paren_token( t )
        end
      end

      #
      # Split the leading '(' and trailing ')' off one token.
      #
      def self.split_paren_token( token )
        opens = []
        while token.length > 1 && token.start_with?( OPEN_PAREN )
          opens << OPEN_PAREN
          token = token[ 1..-1 ]
        end
        closes = []
        while token.length > 1 && token.end_with?( CLOSE_PAREN )
          closes << CLOSE_PAREN
          token = token[ 0..-2 ]
        end
        return opens + [ token ] + closes
      end

      #
      # Split tokens into parameters, for a message or a function. Each
      # is the list of its tokens: a single token, or a whole ( ... )
      # group, so a value that's worked out can be one parameter.
      #
      def self.param_groups( tokens )
        tokens = split_parens( tokens )
        groups = []
        i = 0
        while i < tokens.length
          last = param_group_end( tokens, i )
          groups << tokens[ i..last ]
          i = last + 1
        end
        return groups
      end

      #
      # The index of the last token of the parameter starting at i: the
      # ')' that closes a group, or i itself. An unclosed group (reported
      # as a syntax error with the command) runs to the end.
      #
      def self.param_group_end( tokens, i )
        return i unless tokens[ i ] == OPEN_PAREN

        depth = 0
        ( i...tokens.length ).each do |j|
          depth += 1 if tokens[ j ] == OPEN_PAREN
          depth -= 1 if tokens[ j ] == CLOSE_PAREN
          return j if depth.zero?
        end
        return tokens.length - 1
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # The number of errors reported so far.
      #
      def error_count
        return @engine.heap.error.error_count
      end

      #
      # Take the next symbol, an operator or a value, and perform the
      # operation once it has both sides.
      #
      def take_symbol( sym )
        if sym.is_a? Gloo::Core::Op
          missing_value( @op ) if @op
          @op = sym
        elsif @left.nil?
          @left = sym
        else
          @right = sym
        end

        perform_op if @left && @right
      end

      #
      # Is the symbol a logical or, or an and that's logical here: one
      # with true or false on its left? Any other and joins.
      #
      def logical?( sym )
        return true if sym.is_a? OpOr
        return false unless sym.is_a?( OpAnd ) && @left && @op.nil?

        # Work the left side out now, once, and keep it.
        value = evaluate_sym( @left )
        @left = Known.new( value )
        return [ true, false ].include?( value )
      end

      #
      # Work out an and / or at the index: its left side is all that's
      # been worked out so far. The right side is skipped if the left
      # settles it. Returns the index to carry on from.
      #
      def perform_logical( symbols, index )
        op = symbols[ index ]
        last = side_end( symbols, index + 1 )
        if @op || @left.nil? || last == index + 1
          missing_value( @op || op )
          @op = nil
          return index + 1
        end

        answer = truth( evaluate_sym( @left ) )
        unless op.settled_by?( answer )
          answer = side_truth( symbols[ index + 1...last ] )
        end
        @left = Known.new( answer )
        return last
      end

      #
      # Work out a not at the index: turn around everything up to the
      # next and / or. Returns the index to carry on from.
      #
      def perform_not( symbols, index )
        last = side_end( symbols, index + 1 )
        if last == index + 1
          missing_value( symbols[ index ] )
          return last
        end

        answer = side_truth( symbols[ index + 1...last ] )
        take_symbol( Known.new( answer.nil? ? nil : !answer ) )
        return last
      end

      #
      # The index of the next and / or, where a side that starts at the
      # index ends; or the end of the symbols.
      #
      def side_end( symbols, index )
        index += 1 until index >= symbols.length ||
          symbols[ index ].is_a?( OpAnd ) || symbols[ index ].is_a?( OpOr )
        return index
      end

      #
      # Work out one side of a logical word, as true or false; nil if it
      # had an error, which has been reported.
      #
      def side_truth( symbols )
        errors_before = error_count
        value = Expression.new( @engine, [] ).work_out( symbols )
        return nil if error_count > errors_before

        return truth( value )
      end

      #
      # The value as true or false, by the rule for conditions (with a
      # warning for text that's neither).
      #
      def truth( value )
        return Gloo::Objs::Boolean.to_bool( @engine, value )
      end

      #
      # Perform the operation.
      #
      def perform_op
        @op ||= Gloo::Core::Op.default_op
        l = evaluate_sym @left
        r = evaluate_sym @right
        # Known, even with no value: its problem was reported.
        @left = Known.new( apply_op( @op, l, r ) )
        @right = nil
        @op = nil
      end

      #
      # Apply the operator. An operator that can't be used with the value
      # (eg. 'a' / 2), or a division by zero, is a runtime error, and the
      # result is no value. A missing value (nil) was already reported.
      #
      def apply_op( op, left, right )
        op.engine = @engine
        # A number with true or false (5 + true).
        if op.math? && left.is_a?( Numeric ) && [ true, false ].include?( right )
          cant_be_used( op, right )
          return nil
        end

        result = op.perform( left, right )
        if op.is_a?( Gloo::Expr::OpDiv ) && result.is_a?( Float ) &&
           ( result.nan? || result.infinite? )
          raise ZeroDivisionError
        end
        return result unless result.nil? && !left.nil?

        cant_be_used( op, left )
        return nil
      rescue ZeroDivisionError
        @engine.err DIVIDE_BY_ZERO_ERR
        return nil
      end

      #
      # Report an operator that can't be used with the value.
      #
      def cant_be_used( op, value )
        @engine.err "Operator '#{op.class::SYMBOL}' can't be used with '#{value}'."
      end

      #
      # An operator without a value on one side (eg. 'show 1 +') is a
      # syntax error; the best guess is to leave the operator out.
      #
      def missing_value( op )
        @engine.syntax_err "Operator '#{op.class::SYMBOL}' is missing a value."
      end

      #
      # Evaluate the symbol and get a simple value.
      #
      def evaluate_sym( sym )
        return sym.value if sym.is_a? Gloo::Core::Literal
        return sym.value if sym.is_a? Gloo::Expr::Call
        return sym.value if sym.is_a? Known
        return resolve_ref sym if sym.is_a? Gloo::Core::Pn
        # A group: worked out when it's reached, left to right.
        return sym.evaluate if sym.is_a? Gloo::Expr::Expression

        return sym
      end

      #
      # resolve an object reference and get the value.
      #
      def resolve_ref( ref )
        return ref.src if ref.named_color?

        name = ref.src
        ob = ref.resolve
        return ob.value if ob

        # The object is being used as a value, so a missing object is
        # a runtime error (the lookup itself doesn't report it).
        @engine.err Gloo::Core::NotFound.object( name )
        return nil
      end

      #
      # Identify each token in the list.
      #
      def identify_tokens
        tokens = Expression.split_parens( @tokens )
        i = 0
        while i < tokens.length
          token = tokens[ i ]
          if token == OPEN_PAREN
            close = matching_close( tokens, i )
            @symbols << group( tokens[ i + 1...close ] )
            i = close + 1
          else
            # A stray ')' was reported as a syntax error with the
            # command; the best guess is to leave it out.
            @symbols << identify_token( token ) unless token == CLOSE_PAREN
            i += 1
          end
        end
      end

      #
      # The index of the ')' that closes the '(' at open_index. An
      # unclosed group (reported as a syntax error with the command)
      # runs to the end, as the best guess.
      #
      def matching_close( tokens, open_index )
        depth = 0
        ( open_index...tokens.length ).each do |j|
          depth += 1 if tokens[ j ] == OPEN_PAREN
          depth -= 1 if tokens[ j ] == CLOSE_PAREN
          return j if depth.zero?
        end
        return tokens.length
      end

      #
      # A group in the expression: its own expression, worked out when
      # it is reached. An empty group is a syntax error, and no value.
      #
      def group( tokens )
        @engine.syntax_err EMPTY_GROUP_ERR if tokens.empty?

        return Expression.new( @engine, tokens )
      end

      #
      # Identify the tokens and create appropriate symbols.
      #
      def identify_token( token )
        return Gloo::Core::Op.create_op( token ) if Gloo::Core::Op.op?( token )

        return LBoolean.new( token ) if LBoolean.boolean?( token )
        return LInteger.new( token ) if LInteger.integer?( token )
        return LString.new( token ) if LString.string?( token )
        return LDecimal.new( token ) if LDecimal.decimal?( token )
        return Gloo::Expr::Call.new( @engine, token ) if Gloo::Expr::Call.call?( token )

        # last chance: an Object reference
        return Gloo::Core::Pn.new( @engine, token )
      end

    end
  end
end
