# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The text of a top-level object that was unloaded while others from
# its file stay loaded. A save writes it back as it was.
#

module Gloo
  module Persist
    module Source
      class AsideNode

        attr_reader :raw

        #
        # Set up a node with the declaration's exact text, and that of
        # everything under it.
        #
        def initialize( raw )
          @raw = raw
        end

        #
        # The node's exact source text.
        #
        def text
          return @raw
        end

      end
    end
  end
end
