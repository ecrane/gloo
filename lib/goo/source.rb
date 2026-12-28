# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Where the source is: the gloo repo, the core libraries repo, and the
# extensions.
#
# A folder set in goo.yml comes first. Otherwise goo looks: in the
# current folder and the folders in it, then the same one level up, and
# so on to the top. If that finds nothing, it looks the same way from
# goo's own folder. Only folders whose names start with gloo are looked
# in on the way: looking in all of them would be slow, and in a home
# folder makes the Mac ask if goo may see your Documents.
#

module Goo
  class Source

    GEMSPEC = 'gloo.gemspec'.freeze

    # A repo's usual folder name, tried first when several match.
    GLOO_NAME = 'gloo'.freeze
    LIBS_NAME = 'gloo_core_libraries'.freeze

    #
    # Set up to look from the current folder, then goo's own (root).
    #
    def initialize( config, from: Dir.pwd, root: Goo::ROOT )
      @config = config
      @from = from
      @root = root
    end

    #
    # The gloo repo's folder, or nil if it isn't found.
    #
    def gloo
      return @gloo if defined?( @gloo )

      @gloo = configured( 'gloo_path' ) { |dir| self.class.gloo?( dir ) } ||
              look( [ @from, @root ], GLOO_NAME ) { |dir| self.class.gloo?( dir ) }
      return @gloo
    end

    #
    # The core libraries repo's folder, or nil if it isn't found. Looked
    # for near the gloo repo too.
    #
    def libs
      return @libs if defined?( @libs )

      @libs = configured( 'libs_path' ) { |dir| self.class.libs?( dir ) } ||
              look( [ @from, @root, gloo ].compact, LIBS_NAME ) { |dir| self.class.libs?( dir ) }
      return @libs
    end

    #
    # The extensions folder, or nil if there's none: the one set, or the
    # gloo home's.
    #
    def extensions
      set = configured( 'extensions_path' ) { |dir| File.directory?( dir ) }
      return set if set

      dir = File.join( @config.gloo_home, 'extensions' )
      return File.directory?( dir ) ? dir : nil
    end

    #
    # The current folder, in full, with any links followed.
    #
    def here
      return File.realpath( @from )
    end

    #
    # The project the current folder is in, for a command that isn't told
    # which: the gloo repo's folder or one library's, or nil if it's in
    # neither.
    #
    def project
      dir = @from
      loop do
        return dir if self.class.gloo?( dir ) || self.class.library?( dir )

        parent = File.dirname( dir )
        return nil if parent == dir

        dir = parent
      end
    end

    #
    # What's wrong with goo.yml, as messages: it can't be read, or a
    # folder it gives isn't what it should be.
    #
    def problems
      list = [ @config.problem ]
      list << wrong_folder( 'gloo_path', "the gloo source" ) { |dir| self.class.gloo?( dir ) }
      list << wrong_folder( 'libs_path', "the core libraries' source" ) { |dir| self.class.libs?( dir ) }
      list << wrong_folder( 'extensions_path', 'a folder' ) { |dir| File.directory?( dir ) }
      return list.compact
    end

    #
    # Is the folder the gloo repo? The installed gem has a gemspec too,
    # but no tests.
    #
    def self.gloo?( dir )
      return File.file?( File.join( dir, GEMSPEC ) ) && File.directory?( File.join( dir, 'test' ) )
    end

    #
    # Is the folder one library's source: gloo-web, with a gemspec of
    # the same name in it?
    #
    def self.library?( dir )
      name = File.basename( dir )
      return name.start_with?( Gems::PREFIX ) && File.file?( File.join( dir, "#{name}.gemspec" ) )
    end

    #
    # Is the folder the core libraries repo? It holds folders like
    # gloo-web, each with a gemspec of the same name.
    #
    def self.libs?( dir )
      return Dir.glob( 'gloo-*/gloo-*.gemspec', base: dir ).any? do |path|
        folder, file = path.split( '/' )
        file == "#{folder}.gemspec"
      end
    rescue SystemCallError
      # A folder goo may not read isn't one it can use.
      return false
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # The folder set in goo.yml, if it passes the test (the block).
    #
    def configured( setting )
      dir = @config.path( setting )
      return dir && yield( dir ) ? dir : nil
    end

    #
    # The message for a folder set in goo.yml that fails the test, or
    # nil if it's fine or not set.
    #
    def wrong_folder( setting, what )
      dir = @config.path( setting )
      return nil if dir.nil? || yield( dir )

      return "#{setting} in #{@config.file} is #{dir}, which isn't #{what}. Looking for it instead."
    end

    #
    # The first folder that passes the test (the block), looking from
    # each start in turn: the folder, then the folders in it, then the
    # same for its parent, and on up. In each, the usual name is first.
    #
    def look( starts, usual_name, &test )
      starts.each do |start|
        dir = start
        loop do
          found = [ dir, *folders_in( dir, usual_name ) ].find( &test )
          return found if found

          parent = File.dirname( dir )
          break if parent == dir

          dir = parent
        end
      end
      return nil
    end

    #
    # The folders in a folder that could be a repo, going by the name:
    # the usual name first, then others that start with gloo (gloo-main).
    #
    def folders_in( dir, usual_name )
      names = Dir.glob( 'gloo*/', base: dir ).map { |name| name.chomp( '/' ) }
      names = names.sort_by { |name| [ name == usual_name ? 0 : 1, name ] }
      return names.map { |name| File.join( dir, name ) }
    rescue SystemCallError
      return []
    end

  end
end
