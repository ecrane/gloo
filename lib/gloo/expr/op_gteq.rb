# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2025 Eric Crane.  All rights reserved.
#
# Greater than or equal operator.
#

module Gloo
  module Expr
    class OpGteq < Gloo::Core::Op

      SYMBOL = '>='.freeze

      #
      # Perform the operation and return the result.
      #
      def perform( left, right )
        return no_order( left, right ) if boolean_side?( left, right )

        cmp = DtTools.compare_dt( left, right )
        return cmp.is_a?( Integer ) && !cmp.negative? unless cmp == :not_dt

        # Numbers and text: compared by the shared rule.
        cmp = compare( left, right )
        return !cmp.negative? if cmp

        return left >= right.to_i if left.is_a? Integer

        return left >= right.to_f if left.is_a? Numeric

        return false
      end

    end
  end
end
