# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Something goo can't do, with a message that says why. The runner
# shows the message, with no stack trace, and goo exits with 1.
#

module Goo
  class Error < StandardError
  end
end
