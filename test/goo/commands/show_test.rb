require_relative '../goo_test_helper'

class GooShowTest < GooTest

  #
  # A developer's folder with both repos; the gloo folder.
  #
  def make_source
    gloo = make_gloo( 'dev/gloo' )
    write_gemspec( 'dev/gloo/gloo.gemspec', '9.8' )
    make_libs( 'dev/gloo_core_libraries' )
    write_gemspec( 'dev/gloo_core_libraries/gloo-web/gloo-web.gemspec', '1.2' )
    write_gemspec( 'dev/gloo_core_libraries/gloo-new/gloo-new.gemspec', '1.0', '>= 99' )
    return gloo
  end

  #
  # RubyGems' answers: { name => text }.
  #
  def published( texts )
    return Goo::Published.new( ->( name ) { texts[ name ] } )
  end

  #
  # The columns of the library's line.
  #
  def row( out, name )
    return out.lines.find { |line| line.strip.start_with?( "#{name} " ) }.strip.split( /\s{2,}/ )
  end

  def test_show_needs_to_know_what
    assert_equal [ 1, '', "Show what? env or libs.\n" ], goo( 'show' )
    assert_equal [ 1, '', "goo can't show 'x'. It shows env or libs.\n" ], goo( 'show', 'x' )
    assert_equal 1, goo( 'show', 'env', 'x' ).first
  end

  def test_show_env_says_what_to_do_and_exits_with_1
    status, out, err = goo( 'show', 'env', from: make_source, gems: fake_gems( {} ) )
    assert_equal 1, status
    assert_empty err
    assert_match( /fix   gloo +not installed$/, out )
    assert_match( /^To do\n  .* build gloo\n  gem install (--user-install )?gloo-test/, out )
  end

  # Said in the list, so not said first as well.
  def test_show_env_reports_a_bad_goo_yml_once
    write_config( 'goo: [' )
    _, out, err = goo( 'show', 'env' )
    assert_empty err
    assert_match( /fix   goo\.yml +Could not use/, out )
  end

  def test_show_libs
    gems = fake_gems( { 'gloo' => '9.8', 'gloo-web' => '1.1', 'gloo-old' => '0.5' } )
    server = published( 'gloo' => "---\n9.8 a:>= 0|checksum:x\n9.9 a:>= 0|checksum:x\n", 'gloo-web' => "1.1 |checksum:x\n" )
    status, out, err = goo( 'show', 'libs', from: make_source, gems: gems, published: server )
    assert_equal 0, status
    assert_empty err
    assert_equal [ 'gloo', '9.8', '9.8', '9.9', 'a newer one is published' ], row( out, 'gloo' )
    assert_equal [ 'gloo-web', '1.1', '1.2', '1.1', 'the source is newer' ], row( out, 'gloo-web' )
    assert_equal [ 'gloo-new', '-', '1.0', '-', 'needs Ruby >= 99' ], row( out, 'gloo-new' )
    assert_equal [ 'gloo-old', '0.5', '-', '-' ], row( out, 'gloo-old' )
    assert_equal out, goo( 'show', 'lib', from: File.join( @dir, 'dev/gloo' ), gems: gems, published: server )[ 1 ]
  end

  def test_show_libs_with_no_network
    server = Goo::Published.new( ->( _ ) { raise SocketError, 'no network' } )
    status, out, err = goo( 'show', 'libs', from: make_source, gems: fake_gems( { 'gloo' => '9.8' } ), published: server )
    assert_equal 0, status
    assert_equal [ 'gloo', '9.8', '9.8', '?' ], row( out, 'gloo' )
    assert_match( /RubyGems couldn't be reached/, err )
  end

  def test_the_newest_published_version
    texts = { 'gloo' => "9.9 |c\n9.10 |c\n9.11.pre1 |c\n9.8-x86_64-darwin |c\n", 'gloo-a' => nil }
    newest = published( texts ).newest( [ 'gloo-a' ] )
    assert_equal Gem::Version.new( '9.10' ), newest[ 'gloo' ]
    assert_nil newest[ 'gloo-a' ]
  end

  # A server that has never heard of gloo isn't answering the question.
  def test_a_server_without_gloo_counts_as_none
    assert_nil published( 'gloo-a' => "1.0 |c\n" ).newest( [ 'gloo-a' ] )
  end

end
