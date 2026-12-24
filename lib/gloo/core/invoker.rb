# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Resolves, validates and invokes a function. Shared by the
# `invoke`/`~>` verb (lib/gloo/verbs/invoke.rb) and inline calls
# inside any expression (lib/gloo/expr/call.rb), so both go through
# the same error handling instead of maintaining two copies of it.
#

module Gloo
  module Core
    class Invoker

      NO_TARGET_ERR = 'Missing function reference!'.freeze
      NOT_FUNCTION_ERR = 'Not a function: '.freeze
      OPERATOR_ERR = "'%s' can't be a parameter. To pass a value that's " \
        'worked out, put it in parentheses: ( %s ).'.freeze
      PARAM_COUNT_ERR = 'Too many parameters for function: '.freeze

      #
      # Resolve, validate and invoke the function at the given
      # target path, with the given raw (unevaluated) arg tokens.
      # For any failure, reports an error, puts false in `it` and
      # returns nil - before the call (see failed), or inside the
      # function itself (see Function#invoke).
      #
      def self.invoke( engine, target, arg_tokens )
        if target.nil? || target.to_s.strip.empty?
          engine.syntax_err NO_TARGET_ERR
          return failed( engine )
        end

        func = resolve_function( engine, target )
        return failed( engine ) unless func

        # An arg that couldn't be worked out was already reported, but
        # the function's own error tracking would clear it if the call
        # went ahead.
        errors_before = engine.heap.error.error_count
        return failed( engine ) unless no_operators?( engine, arg_tokens )

        args = evaluate_arg_tokens( engine, arg_tokens )
        return failed( engine ) if engine.heap.error.error_count > errors_before
        return failed( engine ) unless params_count_ok?( engine, func, args )

        return invoke_function( engine, func, args )
      end

      #
      # The function couldn't be called (the problem was already
      # reported): put false in `it`, and return nil.
      #
      def self.failed( engine )
        engine.heap.it.set_to false
        return nil
      end

      #
      # Resolve the function object at the target path. Reports an
      # error and returns nil if the path doesn't resolve to
      # anything, or resolves to an object that isn't a function.
      #
      def self.resolve_function( engine, target )
        pn = Gloo::Core::Pn.new( engine, target )
        func = pn.resolve

        unless func
          engine.err Gloo::Core::NotFound.object( target )
          return nil
        end

        unless func.is_function?
          engine.err "#{NOT_FUNCTION_ERR}#{target}"
          return nil
        end

        return func
      end

      #
      # An operator can only be in a group: 'n - 1' would be three
      # params. Reports a syntax error and returns false if one is on
      # its own.
      #
      def self.no_operators?( engine, tokens )
        groups = Gloo::Expr::Expression.param_groups( tokens || [] )
        i = groups.index { |g| g.size == 1 && Gloo::Core::Op.op?( g.first ) }
        return true unless i

        around = groups[ [ i - 1, 0 ].max..i + 1 ].flatten.join( ' ' )
        engine.syntax_err format( OPERATOR_ERR, groups[ i ].first, around )
        return false
      end

      #
      # Work out the params from their raw tokens: each is a literal, an
      # object, or a ( ... ) group, worked out as an expression and
      # passed as one value. The same for the invoke verb and inline
      # calls.
      #
      def self.evaluate_arg_tokens( engine, tokens )
        return Gloo::Expr::Expression.param_groups( tokens || [] ).map do |group|
          Gloo::Expr::Expression.new( engine, group ).evaluate
        end
      end

      #
      # Is there a param for every arg given? Reports an error and
      # returns false if there are too many. Fewer is fine: the params
      # left out keep the values they have.
      #
      def self.params_count_ok?( engine, func, args )
        most = func.params_hash&.keys&.length || 0
        return true if args.count <= most

        engine.err "#{PARAM_COUNT_ERR}#{func.pn} (takes #{most}, got #{args.count})"
        return false
      end

      #
      # Invoke the function and return its result.
      #
      def self.invoke_function( engine, func, args )
        engine.log.debug "invoking function: #{func.pn}"
        result = func.invoke( args )
        engine.log.debug "function returned: #{result}"
        return result
      end

    end
  end
end
