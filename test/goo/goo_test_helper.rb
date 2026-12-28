require 'test_helper'
require 'tmpdir'
require 'fileutils'
require 'stringio'
require 'minitest/mock'
require 'goo'

#
# Shared by goo's tests: a scratch folder laid out like a developer's,
# with a gloo home beside it, so no test sees this machine's own.
#
class GooTest < BaseTest

  #
  # Make the scratch folder.
  #
  def setup
    @dir = File.realpath( Dir.mktmpdir )
    @home = File.join( @dir, 'home', 'gloo' )
    FileUtils.mkdir_p( @home )
  end

  #
  # Remove it.
  #
  def teardown
    FileUtils.rm_rf( @dir )
  end

  #
  # Make a folder that looks like the gloo repo; its path.
  #
  def make_gloo( path )
    dir = File.join( @dir, path )
    write( "#{path}/gloo.gemspec" )
    write( "#{path}/lib/VERSION", '9.8' )
    FileUtils.mkdir_p( File.join( dir, 'test' ) )
    return dir
  end

  #
  # Make a folder that looks like the core libraries repo; its path.
  #
  def make_libs( path )
    write( "#{path}/gloo-web/gloo-web.gemspec" )
    write( "#{path}/gloo-web/lib/web.rb" )
    return File.join( @dir, path )
  end

  #
  # Write a file in the scratch folder.
  #
  def write( path, text = '' )
    file = File.join( @dir, path )
    FileUtils.mkdir_p( File.dirname( file ) )
    File.write( file, text )
    return file
  end

  #
  # Write goo.yml.
  #
  def write_config( text )
    write( 'home/gloo/config/goo.yml', text )
  end

  #
  # The source finder, looking from the folder. goo's own folder is one
  # with nothing in it, unless given.
  #
  def source_from( dir, root: @home )
    return Goo::Source.new( Goo::Config.new( @home ), from: dir, root: root )
  end

  #
  # Gems that aren't this machine's: those given ({ name => version })
  # are installed, and nothing they need is missing, unless named.
  #
  def fake_gems( installed, missing: [] )
    gems = Goo::Gems.new
    gems.define_singleton_method( :installed ) do |name|
      installed[ name ] && Gem::Version.new( installed[ name ] )
    end
    gems.define_singleton_method( :installed_libraries ) do
      installed.keys.select { |name| name.start_with?( 'gloo-' ) }
    end
    gems.define_singleton_method( :missing_for ) { |_name| missing }
    gems.define_singleton_method( :missing ) { |_spec| [] }
    return gems
  end

  #
  # Write a gemspec that can be loaded.
  #
  def write_gemspec( path, version, ruby = '>= 3.2' )
    name = File.basename( path, '.gemspec' )
    write( path, <<~RUBY )
      Gem::Specification.new do |s|
        s.name = '#{name}'
        s.version = '#{version}'
        s.summary = 'x'
        s.authors = [ 'x' ]
        s.required_ruby_version = '#{ruby}'
      end
    RUBY
  end

  #
  # Run goo with the words, from the folder. Gives back the exit status,
  # what it showed, and what it reported. It never asks RubyGems.
  #
  def goo( *words, from: @dir, gems: Goo::Gems.new, published: Goo::Published.new( ->( _ ) { nil } ) )
    out = StringIO.new
    err = StringIO.new
    config = Goo::Config.new( @home )
    source = Goo::Source.new( config, from: from, root: @home )
    status = Goo::Runner.new(
      out: Goo::Output.new( out, err ), config: config, source: source,
      gems: gems, published: published ).run( words )
    return status, out.string, err.string
  end

end
