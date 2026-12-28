# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Runs a project's tests, unit and gloo, each in a new process set up so
# that everything tested is the source: gloo's, and every library's.
#

module Goo
  class Tester

    # Loads the test files it's given. (minitest reads ARGV itself, for
    # its own options, so it's emptied.)
    LOAD_FILES = 'ARGV.shift( ARGV.size ).each { |file| require file }'.freeze

    # For an extension: loads gloo's test helper, which its code needs.
    LOAD_HELPER = "require 'test_helper'; ".freeze

    # Runs the installed gloo.
    INSTALLED_GLOO = "load Gem.activate_bin_path( 'gloo', 'gloo', '>= 0' )".freeze

    # What the unit tests need.
    UNIT_GEMS = %w[minitest minitest-mock].freeze

    #
    # Set up with where the source is and the machine's gems.
    #
    def initialize( source, gems, launcher, env: ENV )
      @source = source
      @gems = gems
      @launcher = launcher
      @env = env
    end

    #
    # The gems the project's tests need that aren't installed, as names.
    # A library's own gem too, even to test its source: load lib asks
    # RubyGems for it first, and downloads one that's missing.
    #
    def missing( project, unit: [], gloo: [], installed: false )
      needed = []
      needed += UNIT_GEMS if unit.any?
      needed += [ 'gloo-test', *( project.libraries_loaded( gloo ) & known_libraries ) ] if gloo.any?
      lost = needed.reject { |name| @gems.installed( name ) }
      return lost | needed_by_source( project ) unless installed

      return lost | ( @gems.installed( 'gloo' ) ? [] : [ 'gloo' ] )
    end

    #
    # Run the unit test files. Did they pass?
    #
    def run_unit( project, files )
      paths = [ 'lib', 'test' ].map { |name| File.join( project.dir, name ) }
      # An extension has no test helper of its own: it uses gloo's.
      paths += [ 'lib', 'test' ].map { |name| File.join( @source.gloo, name ) } if project.kind == :extension
      code = project.code_files
      script = code.empty? ? LOAD_FILES : LOAD_HELPER + LOAD_FILES
      command = [ Gem.ruby, *paths.flat_map { |path| [ '-I', path ] }, '-e', script, '--', *code, *files ]
      return @launcher.run( environment, command, project.dir )
    end

    #
    # Run the gloo test files, with gloo and the libraries from source, or
    # the installed ones. Did they pass?
    #
    def run_gloo( project, files, installed: false )
      gloo = installed ? [ '-e', INSTALLED_GLOO, '--' ] : [ run_file ]
      command = [ Gem.ruby, *gloo, '--test', '--quiet', *files ]
      return @launcher.run( environment( installed: installed ), command, project.dir )
    end

    #
    # Become gloo, from source, with the arguments.
    #
    def become_gloo( args )
      @launcher.become( { 'RUBYLIB' => ruby_lib( source_libs ) }, [ Gem.ruby, run_file, *args ] )
    end

    #
    # What gloo's source needs that isn't installed.
    #
    def missing_for_gloo
      spec = @gems.in_source( @source.gloo, 'gloo' )
      return spec ? @gems.missing( spec ) : []
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # What gloo's source and the project's need that isn't installed.
    #
    def needed_by_source( project )
      @for_gloo ||= missing_for_gloo
      own = project.spec && project.kind != :gloo ? @gems.missing( project.spec ) - [ 'gloo' ] : []
      return @for_gloo | own
    end

    #
    # The names of the libraries whose source is here. (A test can load
    # one that doesn't exist, to see the error.)
    #
    def known_libraries
      return @known_libraries ||= Libraries.new( @source, @gems ).all.map( &:name )
    end

    #
    # The changes to the environment that tests need: where to find the
    # source, text as UTF-8, and a user name (gloo.user).
    #
    def environment( installed: false )
      # Not RUBYLIB's own folders for the installed ones: they could be source.
      lib = installed ? mock_lib.join( File::PATH_SEPARATOR ) : ruby_lib( [ *mock_lib, *source_libs ] )
      env = { 'RUBYLIB' => lib }
      env.merge!( Terminal.utf8( @env ) ) unless Terminal.utf8?( @env )
      env[ 'USER' ] = Terminal.user if @env[ 'USER' ].to_s.empty?
      return env
    end

    #
    # The folders in front of any RUBYLIB already has.
    #
    def ruby_lib( folders )
      return [ *folders, *@env[ 'RUBYLIB' ].to_s.split( File::PATH_SEPARATOR ) ].uniq.join( File::PATH_SEPARATOR )
    end

    #
    # gloo's lib folder and every library's, not only the one tested:
    # gloo-sqlite's tests load gloo-db, and should get its source.
    #
    def source_libs
      libs = @source.libs ? Libraries.new( @source, @gems ).all.select( &:file ).map { |i| File.dirname( i.file ) } : []
      return [ @source.gloo, *libs ].map { |dir| File.join( dir, 'lib' ) }
    end

    #
    # minitest-mock's lib folder, in a list. In front, so an older minitest
    # that has a mock of its own isn't used for it.
    #
    def mock_lib
      dir = @gems.folder( 'minitest-mock' )
      return dir ? [ File.join( dir, 'lib' ) ] : []
    end

    #
    # The file that runs gloo from source.
    #
    def run_file
      return File.join( @source.gloo, 'lib', 'run.rb' )
    end

  end
end
