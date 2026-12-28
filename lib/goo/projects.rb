# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Every project goo knows about: gloo, the libraries in the source
# folder, and the extensions.
#

module Goo
  class Projects

    #
    # Set up with where the source is and the machine's gems.
    #
    def initialize( source, gems )
      @source = source
      @libraries = Libraries.new( source, gems )
    end

    #
    # All of them: gloo, then the libraries, then the extensions that
    # have tests.
    #
    def all
      return @all ||= [ *gloo, *libraries, *extensions ]
    end

    #
    # The project called what was typed (gloo, web, gloo-web, git), or
    # nil. A library comes before an extension of the same name.
    #
    def named( word )
      return all.find { |p| p.name == word && p.kind != :extension } ||
             all.find { |p| p.name == "#{Gems::PREFIX}#{word}" } ||
             all.find { |p| p.name == word }
    end

    #
    # The project the file or folder is in, or nil.
    #
    def containing( path )
      return all.find { |p| p.include?( path ) }
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # gloo itself, in a list, if its source is here.
    #
    def gloo
      return [] unless @source.gloo

      return [ Project.new( :gloo, File.realpath( @source.gloo ), @libraries.gloo.spec ) ]
    end

    #
    # The libraries whose source is here.
    #
    def libraries
      return @libraries.all.select( &:file ).map do |item|
        Project.new( :library, File.realpath( File.dirname( item.file ) ), item.spec )
      end
    end

    #
    # The extensions with a test folder.
    #
    def extensions
      return [] unless @source.extensions

      root = File.realpath( @source.extensions )
      return Dir.glob( '*/test/', base: root ).sort.map do |path|
        Project.new( :extension, File.join( root, path.split( '/' ).first ) )
      end
    end

  end
end
