# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The gems on this machine, and those in the source folders. Read with
# RubyGems' own classes, not by running gem.
#

require 'stringio'

module Goo
  class Gems

    # A gloo library's gem name starts with this.
    PREFIX = 'gloo-'.freeze

    #
    # The newest installed version of the gem, or nil if there's none.
    #
    def installed( name )
      return specs( name ).map( &:version ).max
    end

    #
    # The folder of the newest installed version of the gem, or nil.
    #
    def folder( name )
      return specs( name ).max_by( &:version )&.full_gem_path
    end

    #
    # The names of the gloo libraries that are installed.
    #
    def installed_libraries
      return Gem::Specification.map( &:name ).select { |n| n.start_with?( PREFIX ) }.uniq.sort
    end

    #
    # What the gem needs that isn't installed, as gem names: going by
    # its newest installed version.
    #
    def missing_for( name )
      spec = specs( name ).max_by( &:version )
      return spec ? missing( spec ) : []
    end

    #
    # What the specification needs that isn't installed, as gem names.
    #
    def missing( spec )
      return spec.runtime_dependencies.reject { |dep| dep.matching_specs.any? }.map( &:name )
    end

    #
    # The specification in a source folder ({dir}/{name}.gemspec), or
    # nil if it can't be read. RubyGems' own complaint about it isn't
    # shown: goo says it (see Libraries::Item#broken?).
    #
    def in_source( dir, name )
      was = $stderr
      $stderr = StringIO.new
      return Gem::Specification.load( File.join( dir, "#{name}.gemspec" ) )
    ensure
      $stderr = was
    end

    #
    # Does this Ruby run the gem the specification is for?
    #
    def runs_here?( spec )
      return spec.required_ruby_version.satisfied_by?( Gem.ruby_version )
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # Every installed version of the gem.
    #
    def specs( name )
      return Gem::Specification.find_all_by_name( name )
    end

  end
end
