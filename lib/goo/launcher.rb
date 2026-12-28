# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Starts other programs (tests, or gloo itself) at the same terminal, so
# their output shows as it happens. Tests of goo give their own.
#

module Goo
  class Launcher

    #
    # Run the command in the folder, with the changes to the
    # environment, and wait for it. Did it go well?
    #
    def run( env, command, dir )
      return system( clean.merge( env ), *command, chdir: dir ) == true
    end

    #
    # Become the command: it takes over from goo, so the current folder,
    # what's typed, Ctrl-C and the exit status are all its own.
    #
    def become( env, command )
      exec( clean.merge( env ), *command )
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # The changes that leave out bundler's settings, if goo was started
    # under it: its Gemfile wouldn't have the core libraries.
    #
    def clean
      return {} unless ENV[ 'RUBYOPT' ].to_s.include?( 'bundler/setup' )

      return ENV.keys.grep( /\ABUNDLE/ ).to_h { |name| [ name, nil ] }.merge( 'RUBYOPT' => nil )
    end

  end
end
