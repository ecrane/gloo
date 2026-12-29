# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Something with tests of its own: gloo, a library or an extension.
#

module Goo
  class Project

    KINDS = %i[gloo library extension].freeze

    attr_reader :kind, :name, :dir, :spec

    #
    # Set up the project in the folder. spec is its gemspec's; an
    # extension has none.
    #
    def initialize( kind, dir, spec = nil )
      @kind = kind
      @dir = dir
      @name = File.basename( dir )
      @name = 'gloo' if kind == :gloo
      @spec = spec
    end

    #
    # The Ruby unit test files, in full. With a path (in full too), only
    # those in it.
    #
    def unit_files( path = nil )
      return within( Dir.glob( File.join( @dir, 'test', '**', '*_test.rb' ) ), path )
    end

    #
    # The gloo test files, in full. gloo's own are in test.gloo.
    #
    def gloo_files( path = nil )
      folder = @kind == :gloo ? 'test.gloo' : 'test'
      return within( Dir.glob( File.join( @dir, folder, '**', '*.test.gloo' ) ), path )
    end

    #
    # The Ruby files unit tests need loaded first: an extension's own
    # code, which its tests leave to whatever runs them.
    #
    def code_files
      return @kind == :extension ? Dir.glob( File.join( @dir, 'src', '**', '*.rb' ) ).sort : []
    end

    #
    # The libraries the gloo tests load, as gem names.
    #
    def libraries_loaded( files = gloo_files )
      return files.flat_map { |file|
        File.read( file, encoding: 'UTF-8' ).scrub.scan( /^\s*load lib (\w+)/ ).flatten
      }.uniq.map { |name| "#{Gems::PREFIX}#{name}" }
    end

    #
    # Is the path the project's folder, or in it?
    #
    def include?( path )
      return path == @dir || path.start_with?( "#{@dir}/" )
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # The files that are the path, or in it; all of them with no path.
    #
    def within( files, path )
      files = files.select { |file| file == path || file.start_with?( "#{path}/" ) } if path && path != @dir
      return files.sort
    end

  end
end
