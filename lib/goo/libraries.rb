# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The core libraries, found by looking: those in the source folder, and
# those installed.
#

module Goo
  class Libraries

    # The libraries gloo's own tests load: gloo-test runs them, and
    # gloo-yaml is the example for loading a library. Keep it to these: a
    # library's own tests belong with the library.
    FOR_TESTS = %w[gloo-test gloo-yaml].freeze

    # What it takes to run gloo's own tests: goo build required.
    REQUIRED = [ 'gloo', *FOR_TESTS ].freeze

    # The core libraries that are published, for a machine without their
    # source. Not looked up on RubyGems: anyone can publish a gem whose
    # name starts with gloo-.
    PUBLISHED = %w[gloo-cli gloo-db gloo-desktop gloo-email gloo-md gloo-mysql
                   gloo-sqlite gloo-test gloo-web gloo-yaml].freeze

    #
    # One library, or gloo itself: its name, its installed version (nil
    # if it isn't), its gemspec file in the source (nil if there's none),
    # what that says (nil if it can't be read), and whether this Ruby
    # runs it.
    #
    Item = Struct.new( :name, :installed, :file, :spec, :runs_here ) do
      #
      # Is there a gemspec that can't be read?
      #
      def broken?
        return !file.nil? && spec.nil?
      end
    end

    #
    # Set up with where the source is and the machine's gems.
    #
    def initialize( source, gems )
      @source = source
      @gems = gems
    end

    #
    # Every library, by name.
    #
    def all
      return ( names_in_source | @gems.installed_libraries ).sort.map do |name|
        item( name, @source.libs && File.join( @source.libs, name ) )
      end
    end

    #
    # gloo and every library there might be a published gem of: those goo
    # knows, and those in the source folder or installed.
    #
    def published_names
      return [ 'gloo', *( PUBLISHED | names_in_source | @gems.installed_libraries ).sort ]
    end

    #
    # The gem's name for what was typed: web or gloo-web.
    #
    def self.full_name( word )
      return word if word == 'gloo' || word.start_with?( Gems::PREFIX )

      return "#{Gems::PREFIX}#{word}"
    end

    #
    # gloo itself.
    #
    def gloo
      return item( 'gloo', @source.gloo )
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # The names of the libraries in the source folder.
    #
    def names_in_source
      return [] unless @source.libs

      return Dir.glob( "#{Gems::PREFIX}*/#{Gems::PREFIX}*.gemspec", base: @source.libs )
                .map { |path| path.split( '/' ) }
                .select { |folder, file| file == "#{folder}.gemspec" }
                .map( &:first )
    end

    #
    # What there is to know about the gem, with its source in dir.
    #
    def item( name, dir )
      file = dir && File.join( dir, "#{name}.gemspec" )
      file = nil unless file && File.file?( file )
      spec = file && @gems.in_source( dir, name )
      return Item.new( name, @gems.installed( name ), file, spec, spec.nil? || @gems.runs_here?( spec ) )
    end

  end
end
