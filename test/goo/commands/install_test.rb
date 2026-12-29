require_relative '../goo_test_helper'

#
# goo install and goo update, with RubyGems' answers made up and gem
# replaced: every command is noted, and nothing is installed.
#
class GooInstallTest < GooTest

  # What the server says: two versions of web, the newest for a newer Ruby.
  SERVER = {
    'gloo' => "---\n7.8 a:>= 0|checksum:x,ruby:>= 3.2\n7.9 a:>= 0|checksum:x,ruby:>= 3.2\n8.0.pre a:>= 0|checksum:x\n",
    'gloo-web' => "1.9 thin:>= 1&< 3|checksum:x,ruby:>= 3.2\n1.10 thin:>= 1|checksum:x,ruby:>= 3.2&< 99,rubygems:>= 0\n2.0 |checksum:x,ruby:>= 99\n",
    'gloo-db' => "1.3 |checksum:x\n",
    'gloo-desktop' => "1.0 |checksum:x,ruby:>= 98\n"
  }.freeze

  #
  # Run goo with the words. An install fails if its gem matches. Gives
  # back the exit status, what it showed and what it reported.
  #
  def run_goo( *words, installed: {}, fails: nil, server: SERVER )
    out = StringIO.new
    err = StringIO.new
    output = Goo::Output.new( out, err )
    gems = fake_gems( installed )
    published = Goo::Published.new( ->( name ) { server.fetch( name, nil ) } )
    @ran = []
    command = lambda do |gem_words, _dir|
      @ran << gem_words
      fails && gem_words.last.match?( fails ) ? [ false, 'the log' ] : [ true, '' ]
    end
    config = Goo::Config.new( @home )
    status = Goo::Runner.new(
      out: output, config: config, source: Goo::Source.new( config, from: @dir, root: @home ), gems: gems,
      published: published, installer: Goo::Installer.new( output, gems, published, command ) ).run( words )
    return status, out.string, err.string
  end

  #
  # What was installed, in order.
  #
  def installs
    return @ran.map( &:last )
  end

  def test_the_newest_this_ruby_runs
    status, out, = run_goo( 'install', 'web' )
    assert_equal 0, status
    assert_equal [ %w[install --no-document gloo-web:1.10] ], @ran
    assert_match( /gloo-web +- +1\.10/, out )
  end

  def test_names_with_or_without_gloo_in_the_order_needed
    run_goo( 'install', 'gloo-web', 'web', 'db', 'gloo' )
    assert_equal %w[gloo:7.9 gloo-db:1.3 gloo-web:1.10], installs
  end

  def test_no_name_is_an_error
    status, _, err = run_goo( 'install' )
    assert_equal 1, status
    assert_includes err, 'Install what?'
  end

  def test_what_cant_be_installed_stops_the_rest
    status, _, err = run_goo( 'install', 'web', 'nope', 'desktop' )
    assert_equal 1, status
    assert_includes err, 'gloo-nope: not published'
    assert_includes err, 'gloo-desktop: needs Ruby >= 98'
    assert_empty @ran
  end

  # Libraries goo knows are tried with no source here; those that can't be
  # installed are left out.
  def test_all
    status, out, = run_goo( 'install', 'all' )
    assert_equal 0, status
    assert_equal %w[gloo:7.9 gloo-db:1.3 gloo-web:1.10], installs
    assert_match( /gloo-desktop +- +- +needs Ruby >= 98/, out )
    assert_match( /gloo-md +- +- +not published/, out )
  end

  def test_up_to_date_or_newer_is_left_alone
    status, out, = run_goo( 'install', 'web', 'gloo', installed: { 'gloo' => '7.10', 'gloo-web' => '1.10' } )
    assert_equal 0, status
    assert_empty @ran
    assert_match( /gloo +7\.10 +7\.10 +newer than the published 7\.9: left alone/, out )
    assert_match( /gloo-web +1\.10 +1\.10 +up to date/, out )
  end

  def test_one_that_fails_doesnt_stop_the_others
    status, out, err = run_goo( 'install', 'web', 'db', fails: /db/ )
    assert_equal 1, status
    assert_equal %w[gloo-db:1.3 gloo-web:1.10], installs
    assert_match( /gloo-db +- +- +NOT INSTALLED/, out )
    assert_includes err, 'the log'
  end

  def test_no_network
    [ %w[install all], %w[update] ].each do |words|
      status, _, err = run_goo( *words, installed: { 'gloo' => '7.8' }, server: {} )
      assert_equal 1, status
      assert_includes err, 'Could not ask RubyGems'
      assert_empty @ran
    end
  end

  def test_update_only_whats_installed
    status, out, = run_goo( 'update', installed: { 'gloo' => '7.8', 'gloo-web' => '1.10', 'gloo-mine' => '0.1' } )
    assert_equal 0, status
    assert_equal %w[gloo:7.9], installs
    assert_match( /gloo +7\.8 +7\.9/, out )
    assert_match( /gloo-mine +0\.1 +0\.1 +not published/, out )
  end

  def test_update_dry_run
    status, out, = run_goo( 'update', '--dry-run', installed: { 'gloo' => '7.8' } )
    assert_equal 0, status
    assert_empty @ran
    assert_match( /gloo +7\.8 +7\.9 +would be updated/, out )
    assert_includes out, 'Nothing was changed.'
  end

  def test_update_with_nothing_installed
    status, _, err = run_goo( 'update' )
    assert_equal 1, status
    assert_includes err, 'goo install all'
  end

  def test_update_takes_no_names
    status, _, err = run_goo( 'update', 'web', installed: { 'gloo' => '7.8' } )
    assert_equal 1, status
    assert_includes err, 'web'
    assert_empty @ran
  end

end
