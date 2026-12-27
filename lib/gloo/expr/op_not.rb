# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Logical not: turns around the answer that follows it. The only
# operator with just one side. (Worked out by the expression.)
#

module Gloo
  module Expr
    class OpNot < Gloo::Core::Op

      SYMBOL = 'not'.freeze

    end
  end
end
