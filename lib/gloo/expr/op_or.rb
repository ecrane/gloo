# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Logical or: is either side true?
# (Worked out by the expression, which may not need the right side.)
#

module Gloo
  module Expr
    class OpOr < Gloo::Core::Op

      SYMBOL = 'or'.freeze

      #
      # Does this left side settle the answer, whatever the right is?
      #
      def settled_by?( left )
        return left == true
      end

    end
  end
end
