require_relative '../goo_test_helper'

class GooGemCommandTest < GooTest

  #
  # Do gems go in the user's folder, if only the folders given can't be
  # written to?
  #
  def user_install?( *locked, dir: @dir, env: {} )
    File.stub( :writable?, ->( path ) { !locked.include?( path ) } ) do
      return Goo::GemCommand.user_install?( env: env, dir: dir )
    end
  end

  def test_rubys_own_folder_if_it_can_be_written_to
    refute user_install?
  end

  def test_the_users_folder_if_not
    assert user_install?( @dir )
    assert user_install?( @dir, env: { 'GEM_HOME' => '' } )
  end

  def test_gem_home_is_left_alone
    refute user_install?( @dir, env: { 'GEM_HOME' => '/gems' } )
  end

  # What counts is whether it could be made.
  def test_a_folder_that_is_not_there_yet
    dir = File.join( @dir, 'gems', '3.2.0' )
    refute user_install?( dir: dir )
    assert user_install?( @dir, dir: dir )
  end

  def test_only_an_install_is_changed
    install = [ 'install', '--no-document', 'x' ]
    build = [ 'build', 'x.gemspec' ]
    assert_equal [ 'install', '--user-install', '--no-document', 'x' ], Goo::GemCommand.with_folder( install, true )
    assert_equal install, Goo::GemCommand.with_folder( install, false )
    assert_equal build, Goo::GemCommand.with_folder( build, true )
  end

  # Nothing is installed: only the words that gem would get are looked at.
  def test_run_uses_it
    given = nil
    fake = ->( _env, *words, **_ ) { given = words; true }
    Goo::GemCommand.stub( :user_install?, true ) do
      Goo::GemCommand.stub( :system, fake ) { Goo::GemCommand.run( [ 'install', 'x' ], @dir ) }
    end
    assert_equal [ 'install', '--user-install', 'x' ], given.last( 3 )
  end

end
