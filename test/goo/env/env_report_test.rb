require_relative '../goo_test_helper'

class GooEnvReportTest < GooTest

  ALL_GEMS = { 'gloo' => '9.8', 'rake' => '13.0', 'minitest' => '6.0', 'minitest-mock' => '5.27',
               'gloo-test' => '1.5', 'gloo-yaml' => '1.3', 'gloo-md' => '1.9',
               'gloo-cli' => '2.0', 'gloo-web' => '1.0', 'gloo-db' => '1.0' }.freeze

  #
  # A developer's folder with both repos; the gloo folder.
  #
  def make_source
    gloo = make_gloo( 'dev/gloo' )
    write_gemspec( 'dev/gloo/gloo.gemspec', '9.8' )
    make_libs( 'dev/gloo_core_libraries' )
    write_gemspec( 'dev/gloo_core_libraries/gloo-web/gloo-web.gemspec', '1.0' )
    write_gemspec( 'dev/gloo_core_libraries/gloo-db/gloo-db.gemspec', '1.0' )
    return gloo
  end

  #
  # The report, on a machine with nothing wrong unless given. gem_dir is
  # Ruby's own gems folder: one that can be written to.
  #
  def report( from: make_source, gems: fake_gems( ALL_GEMS ), env: { 'USER' => 'me' }, encoding: Encoding::UTF_8, gem_dir: @dir )
    return Goo::EnvReport.new( Goo::Config.new( @home ), source_from( from ), gems,
                               env: env, encoding: encoding, gem_dir: gem_dir )
  end

  #
  # The one check with the name.
  #
  def check( report, name )
    return report.sections.values.flatten.find { |c| c.name == name }
  end

  def test_nothing_to_fix
    r = report
    assert_empty r.problems
    assert_empty r.fixes
    assert_equal :ok, check( r, 'gloo' ).state
    assert_equal 'all installed', check( r, 'other libraries' ).found
  end

  # gloo's source is here; gloo-yaml's isn't.
  def test_missing_gems_are_built_if_their_source_is_here
    r = report( gems: fake_gems( ALL_GEMS.reject { |n, _| %w[gloo gloo-yaml rake].include?( n ) } ) )
    assert_equal 2, r.fixes.count
    assert_match( / build gloo\z/, r.fixes.first )
    assert_equal 'gem install gloo-yaml', r.fixes.last
  end

  def test_everything_required_missing_and_its_source_here
    gloo = make_source
    %w[test yaml].each { |n| write_gemspec( "dev/gloo_core_libraries/gloo-#{n}/gloo-#{n}.gemspec", '1.0' ) }
    r = report( from: gloo, gems: fake_gems( {} ) )
    assert_equal 1, r.fixes.count
    assert_match( / build required\z/, r.fixes.first )
  end

  def test_missing_gems_with_no_source_are_one_install
    r = report( gems: fake_gems( ALL_GEMS.reject { |n, _| %w[gloo-yaml gloo-test rake].include?( n ) } ) )
    assert_equal [ 'gem install rake gloo-test gloo-yaml' ], r.fixes
  end

  def test_a_gem_that_gloo_needs
    r = report( gems: fake_gems( ALL_GEMS, missing: [ 'chronic' ] ) )
    assert_equal [ 'gem install chronic' ], r.fixes
    assert_equal 'not installed, needed by gloo', check( r, 'chronic' ).found
  end

  def test_another_library_not_installed_is_only_a_note
    r = report( gems: fake_gems( ALL_GEMS.reject { |n, _| n == 'gloo-db' } ) )
    assert_empty r.fixes
    assert_equal 'not installed: gloo-db', check( r, 'other libraries' ).found
  end

  def test_a_library_that_needs_a_newer_ruby
    gloo = make_source
    write_gemspec( 'dev/gloo_core_libraries/gloo-db/gloo-db.gemspec', '1.0', '>= 99' )
    r = report( from: gloo, gems: fake_gems( ALL_GEMS.reject { |n, _| n == 'gloo-db' } ) )
    assert_empty r.fixes
    assert_equal "needs Ruby >= 99, so it can't be used here", check( r, 'gloo-db' ).found
    assert_equal 'all installed', check( r, 'other libraries' ).found
  end

  def test_a_ruby_too_old_for_gloo
    gloo = make_source
    write_gemspec( 'dev/gloo/gloo.gemspec', '9.8', '>= 99' )
    assert_equal [ 'Install Ruby >= 99: gloo needs it.' ], report( from: gloo ).fixes
  end

  def test_no_word_about_the_gems_folder_if_it_can_be_written_to
    assert_nil check( report, 'gems folder' )
    assert_nil check( report, 'PATH' )
  end

  def test_gems_that_go_in_the_users_folder
    File.stub( :writable?, ->( path ) { path != @dir } ) do
      r = report
      assert_empty r.fixes
      assert_equal :note, check( r, 'gems folder' ).state
      assert_includes check( r, 'gems folder' ).found, Gem.user_dir
      assert_equal :note, check( r, 'PATH' ).state
      assert_includes check( r, 'PATH' ).found, Gem.bindir( Gem.user_dir )
    end
  end

  def test_the_users_gems_are_on_the_path
    path = [ '/usr/bin', Gem.bindir( Gem.user_dir ) ].join( File::PATH_SEPARATOR )
    File.stub( :writable?, ->( dir ) { dir != @dir } ) do
      r = report( env: { 'USER' => 'me', 'PATH' => path } )
      assert_equal :note, check( r, 'gems folder' ).state
      assert_nil check( r, 'PATH' )
    end
  end

  def test_the_install_to_type_goes_in_the_users_folder_too
    gems = fake_gems( ALL_GEMS, missing: [ 'chronic' ] )
    File.stub( :writable?, ->( path ) { path != @dir } ) do
      assert_equal [ 'gem install --user-install chronic' ], report( gems: gems ).fixes
    end
  end

  def test_no_source
    r = report( from: @dir )
    assert_equal 2, r.fixes.count
    assert_match( /gloo_path in .*goo\.yml/, r.fixes.first )
    assert_match( /libs_path in .*goo\.yml/, r.fixes.last )
  end

  def test_a_gemspec_that_cannot_be_read
    gloo = make_source
    file = write( 'dev/gloo_core_libraries/gloo-web/gloo-web.gemspec', 'Gem::Specification.new do' )
    _, err = capture_io { assert_equal [ "Correct #{file}" ], report( from: gloo ).fixes }
    assert_empty err
  end

  def test_a_bad_goo_yml
    write_config( 'goo: [' )
    assert_equal [ "Correct #{@home}/config/goo.yml" ], report.fixes
  end

  def test_no_gloo_home_is_only_a_note_and_none_is_made
    FileUtils.rm_rf( @home )
    r = report
    assert_empty r.fixes
    assert_equal :note, check( r, 'folder' ).state
    refute File.exist?( @home )
  end

  def test_a_gloo_home_that_is_not_a_folder
    FileUtils.rm_rf( @home )
    File.write( @home, '' )
    assert_match( /Move .* away/, report.fixes.first )
  end

  def test_gloo_yml
    assert_equal :note, check( report, 'gloo.yml' ).state

    write( 'home/gloo/config/gloo.yml', "gloo:\n  theme: dark\n" )
    assert_equal :ok, check( report, 'gloo.yml' ).state

    [ 'gloo: [', '', 'words', "other:\n  a: 1\n" ].each do |text|
      write( 'home/gloo/config/gloo.yml', text )
      assert_equal [ "Correct #{@home}/config/gloo.yml" ], report.fixes, text.inspect
    end
  end

  def test_the_locale
    fixes = report( encoding: Encoding::US_ASCII ).fixes
    assert_match( /\Aexport LANG=\S+\.UTF-8\z/, fixes.first )

    fixes = report( encoding: Encoding::US_ASCII, env: { 'USER' => 'me', 'LC_ALL' => 'C' } ).fixes
    assert_match( /\Aexport LC_ALL=/, fixes.first )
  end

  def test_the_user
    # Nothing to fix without one: gloo asks the system.
    r = report( env: {} )
    assert_empty r.fixes
    assert_equal :note, check( r, 'user' ).state
    assert_empty report( env: { 'USERNAME' => 'me' } ).fixes
  end

end
