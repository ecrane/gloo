# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The word and. After a true or false value it's logical: are both true?
# (Worked out by the expression, which may not need the right side.)
# After anything else it joins, exactly as + does:
# put first and ' ' and last into full_name
#

require_relative 'op_plus'

module Gloo
  module Expr
    class OpAnd < Gloo::Expr::OpPlus

      SYMBOL = 'and'.freeze

      #
      # Does this left side settle the answer, whatever the right is?
      #
      def settled_by?( left )
        return left == false
      end

    end
  end
end
