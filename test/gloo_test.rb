require 'test_helper'
require 'open3'
require 'tmpdir'
require File.join( File.dirname( __dir__ ), 'lib', 'gloo.rb' )

class GlooEntryTest < BaseTest

  #
  # For a child Ruby with no UTF-8 locale and a scratch home. The user's
  # own gems folder is in the real home, so say where the gems are.
  #
  def bare_env( home )
    return { 'LANG' => 'C', 'LC_ALL' => 'C', 'HOME' => home, 'GEM_PATH' => Gem.path.join( File::PATH_SEPARATOR ) }
  end

  def test_no_argv_runs_the_cli
    assert_equal [ '--cli' ], Gloo.params_for( [] )
  end

  def test_argv_is_passed_through
    assert_equal [ '--quiet', 'one.gloo' ],
                 Gloo.params_for( [ '--quiet', 'one.gloo' ] )
  end

  def test_params_for_does_not_change_argv
    argv = [ 'one.gloo' ]
    Gloo.params_for( argv )
    assert_equal [ 'one.gloo' ], argv
  end

  # As with LANG not set (cron, some containers). Run as its own process:
  # the setting is for the whole process.
  def test_the_gloo_command_reads_everything_as_utf8
    Dir.mktmpdir do |dir|
      file = File.join( dir, 'sys.gloo' )
      File.write( file, <<~GLOO )
        s [can] :
          c [system] :
            command [string] : printf 'café'
            get_output [bool] : true
            result [string] :
          on_load [script] :
            run ^.c
            show ^.c.result and ' ☑'
      GLOO
      env = bare_env( dir )
      run_file = File.join( File.dirname( __dir__ ), 'lib', 'run.rb' )
      out, = Open3.capture2e( env, Gem.ruby, run_file, file, stdin_data: '' )
      assert_equal 'café ☑', out.force_encoding( 'UTF-8' ).strip
    end
  end

  # gloo reads with Reline, which is one of its gems. Ruby's readline
  # isn't, and can be missing.
  def test_starts_without_readline
    Dir.mktmpdir do |dir|
      File.write( File.join( dir, 'readline.rb' ), "raise LoadError, 'no readline here'\n" )
      run_file = File.join( File.dirname( __dir__ ), 'lib', 'run.rb' )
      out, status = Open3.capture2e( bare_env( dir ), Gem.ruby, '-I', dir, run_file, '--version', stdin_data: '' )
      assert status.success?, out
      assert_includes out, Gloo::App::Info::VERSION
    end
  end

  def test_params_are_utf8
    param = Gloo.params_for( [ 'café'.dup.force_encoding( 'US-ASCII' ) ] ).first
    assert_equal 'café', param
  end

  # A Ruby program that runs gloo inside itself keeps its own.
  def test_an_engine_leaves_the_encoding_alone
    code = "require 'gloo'; Gloo::App::Engine.new( Gloo::App::EngineContext.new( [] ) ).start; " \
           'print Encoding.default_external'
    lib = File.join( File.dirname( __dir__ ), 'lib' )
    Dir.mktmpdir do |dir|
      out, = Open3.capture2e( bare_env( dir ), Gem.ruby, '-I', lib, '-e', code )
      assert_equal 'US-ASCII', out
    end
  end

end
