# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Runs RubyGems' gem command, for building and installing.
#

require 'tempfile'

module Goo
  module GemCommand

    # The same as typing gem, but certain to be this Ruby's.
    GEM = [ Gem.ruby, '-e', "require 'rubygems/gem_runner'; Gem::GemRunner.new.run( ARGV.clone )", '--' ].freeze

    # Installs in the user's own gems folder, not Ruby's.
    USER_INSTALL = '--user-install'.freeze

    #
    # Run gem with the words, in the folder. In a new process, with none
    # of this one's bundler settings: true if it worked, and its output.
    # The output goes by way of a file: read as it comes (Open3), a
    # Ctrl-C would leave Ruby complaining about the closed stream.
    #
    def self.run( words, dir )
      words = with_folder( words )
      env = ENV.keys.grep( /\ABUNDLE/ ).to_h { |name| [ name, nil ] }
      Tempfile.create( 'goo-log' ) do |log|
        worked = system( env.merge( 'RUBYOPT' => nil ), *GEM, *words, chdir: dir, out: log, err: log )
        return worked == true, File.read( log.path, encoding: 'UTF-8' ).scrub
      end
    end

    #
    # The words, with an install sent to the user's own gems folder if
    # it has to go there.
    #
    def self.with_folder( words, user = user_install? )
      return words unless user && words.first == 'install'

      return [ 'install', USER_INSTALL, *words.drop( 1 ) ]
    end

    #
    # Do gems have to go in the user's own folder? They do if Ruby's
    # can't be written to, as with a system Ruby: not every RubyGems
    # falls back by itself. With GEM_HOME set, the user has chosen.
    #
    def self.user_install?( env: ENV, dir: Gem.dir )
      return false unless env[ 'GEM_HOME' ].to_s.empty?

      # Not there yet: it's made by the first install, if it can be.
      dir = File.dirname( dir ) until File.exist?( dir )
      return !File.writable?( dir )
    end

  end
end
