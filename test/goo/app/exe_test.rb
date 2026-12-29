require_relative '../goo_test_helper'
require 'open3'
require 'rbconfig'

#
# goo as a program, on a fresh copy of the source: no git, no gems.
#
class GooExeTest < GooTest

  #
  # Copy what goo needs of the source to a scratch folder, and run it
  # there in a new Ruby that has no gems but Ruby's own.
  #
  def goo_with_no_gems( *words )
    root = File.expand_path( '../../..', __dir__ )
    copy = make_gloo( 'src/gloo' )
    write_gemspec( 'src/gloo/gloo.gemspec', '9.8' )
    FileUtils.cp_r( [ File.join( root, 'exe' ), File.join( root, 'lib' ) ], copy )
    none = File.join( @dir, 'no_gems' )
    env = { 'GEM_HOME' => none, 'GEM_PATH' => none, 'RUBYLIB' => nil, 'RUBYOPT' => nil,
            'BUNDLE_GEMFILE' => nil, 'HOME' => File.join( @dir, 'home' ), 'LANG' => 'C', 'LC_ALL' => 'C' }
    return Open3.capture3( env, RbConfig.ruby, 'gloo/exe/goo', *words, chdir: File.dirname( copy ) )
  end

  def test_help_with_no_gems
    out, err, status = goo_with_no_gems( 'help' )
    assert_empty err
    assert status.success?
    assert_match( /developer tool/, out )
  end

  def test_version_with_no_gems
    out, err, status = goo_with_no_gems( 'version' )
    assert_empty err
    assert status.success?
    assert_match( /gloo gem +not installed/, out )
    assert_match( %r{gloo +#{@dir}/src/gloo}, out )
  end

  def test_show_env_with_no_gems_makes_nothing
    out, err, status = goo_with_no_gems( 'show', 'env' )
    assert_empty err
    assert_equal 1, status.exitstatus
    assert_match( %r{ruby gloo/exe/goo build gloo$}, out )
    assert_equal [ 'gloo' ], Dir.children( File.join( @dir, 'home' ) )
    assert_empty Dir.children( @home )
  end

  def test_the_exit_status
    _, err, status = goo_with_no_gems( 'nope' )
    assert_equal 1, status.exitstatus
    assert_match( /no 'nope' command/, err )
  end

  # gloo's own programs shouldn't load goo.
  def test_gloo_does_not_load_goo
    lib = File.expand_path( '../../../lib/dependencies.rb', __dir__ )
    out, = Open3.capture2e( RbConfig.ruby, '-e', "require '#{lib}'; print defined?( Goo ).inspect" )
    assert_equal 'nil', out
  end

end
