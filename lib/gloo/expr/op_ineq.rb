# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2025 Eric Crane.  All rights reserved.
#
# Inequality operator.
#

module Gloo
  module Expr
    class OpIneq < Gloo::Core::Op

      SYMBOL = '!='.freeze

      #
      # Perform the operation and return the result.
      #
      def perform( left, right )
        return !same_boolean?( left, right ) if boolean_side?( left, right )

        cmp = DtTools.compare_dt( left, right )
        return cmp.is_a?( Integer ) && cmp != 0 unless cmp == :not_dt

        # Numbers and text: compared by the shared rule.
        cmp = compare( left, right )
        return !cmp.zero? if cmp

        return left != right.to_s if left.is_a? String

        return left != right.to_i if left.is_a? Integer

        return left != right.to_f if left.is_a? Numeric
        
        return false
      end

    end
  end
end
