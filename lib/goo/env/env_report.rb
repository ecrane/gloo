# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Is this machine ready for gloo development? A list of checks, each
# with what was found and, if something's wrong, what to do. Looking
# changes nothing: no file or folder is made.
#

require 'yaml'

module Goo
  class EnvReport

    # A check's state. A note is worth knowing, but nothing to fix.
    OK = :ok
    FIX = :fix
    NOTE = :note

    #
    # One check: its state, what it's about, what was found, what to do
    # about it, and the gems that installing would fix it.
    #
    Check = Struct.new( :state, :name, :found, :fix, :gems )

    # For when the gloo source isn't there to say.
    RUBY_NEEDED = '>= 3.2'.freeze

    # What the tests need: Ruby gems for the unit tests, and the
    # libraries that gloo's own gloo tests load.
    TEST_GEMS = [ *Builder::TOOLS, *Libraries::FOR_TESTS ].freeze

    GLOO_YML = 'gloo.yml'.freeze

    #
    # Set up. env, encoding and gem_dir (Ruby's own gems folder) are this
    # process's, unless a test gives others.
    #
    def initialize( config, source, gems, env: ENV, encoding: Encoding.default_external, gem_dir: Gem.dir )
      @config = config
      @source = source
      @gems = gems
      @env = env
      @encoding = encoding
      @user_install = GemCommand.user_install?( env: env, dir: gem_dir )
      @libraries = Libraries.new( source, gems )
    end

    #
    # Every check, under its heading: { heading => checks }.
    #
    def sections
      return @sections ||= {
        'Ruby' => ruby_checks,
        'Gems' => folder_notes + gem_checks,
        'Source' => source_checks,
        'Gloo home' => home_checks,
        'Terminal' => terminal_checks
      }
    end

    #
    # The checks with something to fix.
    #
    def problems
      return sections.values.flatten.select { |c| c.state == FIX }
    end

    #
    # What to do, in order: build the missing gems whose source is here,
    # install the others, then the rest.
    #
    def fixes
      gems = problems.flat_map { |c| c.gems.to_a }.uniq
      build = gems & sources
      # Building installs the unit tests' tools too.
      gems -= build + Builder::TOOLS if build.any?

      steps = []
      steps << "#{Goo.typed} build #{( Libraries::REQUIRED - build ).empty? ? 'required' : short( build )}" if build.any?
      steps << GemCommand.with_folder( [ 'install', *gems ], @user_install ).unshift( 'gem' ).join( ' ' ) if gems.any?
      return steps + problems.map( &:fix ).compact.uniq
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # The names of the gems that can be built from source here.
    #
    def sources
      return [ @libraries.gloo, *@libraries.all ].select { |lib| lib.spec && lib.runs_here }.map( &:name )
    end

    #
    # The names as goo build takes them: web, not gloo-web.
    #
    def short( names )
      return names.map { |name| name.delete_prefix( Gems::PREFIX ) }.join( ' ' )
    end

    #
    # Is this Ruby new enough for gloo, and for each library?
    #
    def ruby_checks
      gloo = @libraries.gloo.spec
      needed = gloo ? gloo.required_ruby_version : Gem::Requirement.new( RUBY_NEEDED )
      if needed.satisfied_by?( Gem.ruby_version )
        list = [ ok( 'Ruby', RUBY_VERSION ) ]
      else
        list = [ fix( 'Ruby', RUBY_VERSION, "Install Ruby #{needed}: gloo needs it." ) ]
      end

      too_new = @libraries.all.reject( &:runs_here )
      return list + too_new.map { |lib| note( lib.name, "needs Ruby #{lib.spec.required_ruby_version}, so it can't be used here" ) }
    end

    #
    # If gems go in the user's own folder: where that is, and whether
    # the commands that come with them can be run by name.
    #
    def folder_notes
      return [] unless @user_install

      list = [ note( 'gems folder', "#{Gem.user_dir}, as Ruby's own can't be written to" ) ]
      bin = Gem.bindir( Gem.user_dir )
      return list if @env[ 'PATH' ].to_s.split( File::PATH_SEPARATOR ).include?( bin )

      return list << note( 'PATH', "#{bin} isn't on it, so gloo and goo can't be run by name" )
    end

    #
    # gloo, what it needs, what the tests need, and the other libraries.
    #
    def gem_checks
      list = [ gem_check( 'gloo' ), *needed_gems.map { |name| missing_gem( name, 'needed by gloo' ) } ]
      list += TEST_GEMS.map { |name| gem_check( name, 'for the tests' ) }

      others = @libraries.all.select( &:runs_here ).reject { |lib| TEST_GEMS.include?( lib.name ) }
      missing = others.reject( &:installed ).map( &:name )
      return list if others.empty?
      return list << ok( 'other libraries', 'all installed' ) if missing.empty?

      return list << note( 'other libraries', "not installed: #{missing.join( ', ' )}" )
    end

    #
    # What gloo needs that isn't installed: the installed gloo, and the
    # source, which may need something new.
    #
    def needed_gems
      names = @gems.missing_for( 'gloo' )
      spec = @libraries.gloo.spec
      names |= @gems.missing( spec ) if spec && @gems.installed( 'gloo' )
      return names
    end

    #
    # Is the gem installed?
    #
    def gem_check( name, why = nil )
      version = @gems.installed( name )
      return version ? ok( name, version.to_s ) : missing_gem( name, why )
    end

    #
    # A gem that isn't installed.
    #
    def missing_gem( name, why )
      return Check.new( FIX, name, [ 'not installed', why ].compact.join( ', ' ), nil, [ name ] )
    end

    #
    # Where the source is, and what's wrong with goo.yml.
    #
    def source_checks
      list = @source.problems.map { |problem| fix( Config::FILE_NAME, problem, "Correct #{@config.file}" ) }
      list << folder_check( 'gloo', @source.gloo, "Put gloo's source in this folder or one next to it, or set gloo_path" )
      list << folder_check( 'libraries', @source.libs, "Put the core libraries' source next to gloo's, or set libs_path" )
      list += [ @libraries.gloo, *@libraries.all ].select( &:broken? ).map do |lib|
        fix( lib.name, "its gemspec can't be read", "Correct #{lib.file}" )
      end
      ext = @source.extensions
      return list << ( ext ? ok( 'extensions', ext ) : note( 'extensions', 'none' ) )
    end

    #
    # Was the source folder found? If not, how to fix it: a sentence
    # that ends with the setting to use.
    #
    def folder_check( name, dir, how )
      return dir ? ok( name, dir ) : fix( name, 'not found', "#{how} in #{@config.file}" )
    end

    #
    # The gloo home and gloo.yml. gloo makes them when it first runs, so
    # not being there is only worth a note.
    #
    def home_checks
      home = @config.gloo_home
      return [ note( 'folder', "#{home}, not there yet; gloo makes it when it first runs" ) ] unless File.exist?( home )
      return [ fix( 'folder', "#{home} isn't a folder", "Move #{home} away: gloo needs a folder there" ) ] unless File.directory?( home )
      return [ fix( 'folder', "#{home} can't be written to", "Give yourself write access to #{home}" ) ] unless File.writable?( home )

      return [ ok( 'folder', home ), settings_check( File.join( home, 'config', GLOO_YML ) ) ]
    end

    #
    # Can gloo's settings file be read?
    #
    def settings_check( file )
      return note( GLOO_YML, 'not there yet; gloo makes it when it first runs' ) unless File.exist?( file )

      data = YAML.safe_load( File.read( file, encoding: 'UTF-8' ), aliases: true )
      return ok( GLOO_YML, 'can be read' ) if data.is_a?( Hash ) && data[ 'gloo' ].is_a?( Hash )

      return fix( GLOO_YML, "has no 'gloo:' section with settings in it", "Correct #{file}" )
    rescue SystemCallError, Psych::Exception => e
      return fix( GLOO_YML, "can't be read: #{e.message}", "Correct #{file}" )
    end

    #
    # A UTF-8 locale, for text that isn't plain ASCII, and the user's
    # name, for gloo.user.
    #
    def terminal_checks
      return [ locale_check, user_check ]
    end

    #
    # Is text read as UTF-8?
    #
    def locale_check
      return ok( 'locale', 'UTF-8' ) if @encoding == Encoding::UTF_8

      name, value = Terminal.utf8( @env ).first
      return fix( 'locale', "#{@encoding}, not UTF-8", "export #{name}=#{value}" )
    end

    #
    # Is the user's name set? gloo.user manages without.
    #
    def user_check
      name = [ @env[ 'USER' ], @env[ 'USERNAME' ] ].find { |n| !n.to_s.strip.empty? }
      return ok( 'user', name ) if name

      return note( 'user', 'USER is not set; gloo asks the system instead' )
    end

    #
    # A check that went well.
    #
    def ok( name, found )
      return Check.new( OK, name, found )
    end

    #
    # Something worth knowing.
    #
    def note( name, found )
      return Check.new( NOTE, name, found )
    end

    #
    # Something to fix, and how.
    #
    def fix( name, found, how )
      return Check.new( FIX, name, found, how )
    end

  end
end
