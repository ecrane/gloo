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

    #
    # Run gem with the words, in the folder. In a new process, with none
    # of this one's bundler settings: true if it worked, and its output.
    # The output goes by way of a file: read as it comes (Open3), a
    # Ctrl-C would leave Ruby complaining about the closed stream.
    #
    def self.run( words, dir )
      env = ENV.keys.grep( /\ABUNDLE/ ).to_h { |name| [ name, nil ] }
      Tempfile.create( 'goo-log' ) do |log|
        worked = system( env.merge( 'RUBYOPT' => nil ), *GEM, *words, chdir: dir, out: log, err: log )
        return worked == true, File.read( log.path, encoding: 'UTF-8' ).scrub
      end
    end

  end
end
