require_relative '../goo_test_helper'

class GooSourceTest < GooTest

  def test_finds_both_repos_from_inside_gloo
    gloo = make_gloo( 'dev/gloo' )
    libs = make_libs( 'dev/gloo_core_libraries' )
    [ gloo, File.join( gloo, 'lib' ) ].each do |dir|
      assert_equal gloo, source_from( dir ).gloo
      assert_equal libs, source_from( dir ).libs
    end
  end

  def test_finds_both_repos_from_inside_a_library
    gloo = make_gloo( 'dev/gloo' )
    libs = make_libs( 'dev/gloo_core_libraries' )
    source = source_from( File.join( libs, 'gloo-web', 'lib' ) )
    assert_equal gloo, source.gloo
    assert_equal libs, source.libs
  end

  def test_finds_both_repos_from_the_folder_they_are_in
    gloo = make_gloo( 'dev/gloo' )
    libs = make_libs( 'dev/gloo_core_libraries' )
    source = source_from( File.join( @dir, 'dev' ) )
    assert_equal gloo, source.gloo
    assert_equal libs, source.libs
  end

  def test_nothing_found
    source = source_from( @dir )
    assert_nil source.gloo
    assert_nil source.libs
    assert_nil source.extensions
    assert_empty source.problems
  end

  def test_the_nearest_copy_wins
    make_gloo( 'dev/gloo' )
    copy = make_gloo( 'dev/exports/gloo' )
    assert_equal copy, source_from( File.join( @dir, 'dev', 'exports' ) ).gloo
  end

  def test_a_copy_with_another_name_is_found_but_the_usual_name_is_first
    other = make_gloo( 'dev/gloo-copy' )
    assert_equal other, source_from( File.join( @dir, 'dev' ) ).gloo

    usual = make_gloo( 'dev/gloo' )
    assert_equal usual, source_from( File.join( @dir, 'dev' ) ).gloo
  end

  def test_other_folders_are_not_looked_in
    copy = make_gloo( 'dev/my_copy' )
    assert_nil source_from( File.join( @dir, 'dev' ) ).gloo
    assert_equal copy, source_from( copy ).gloo
  end

  def test_a_folder_that_cannot_be_read_is_passed_over
    shut = File.join( @dir, 'dev', 'gloo_shut' )
    FileUtils.mkdir_p( shut )
    File.chmod( 0, shut )
    libs = make_libs( 'dev/gloo_with_libs' )
    assert_equal libs, source_from( File.join( @dir, 'dev' ) ).libs
  ensure
    File.chmod( 0o755, shut )
  end

  def test_looks_near_goo_itself_when_the_current_folder_has_nothing
    gloo = make_gloo( 'dev/gloo' )
    libs = make_libs( 'dev/gloo_core_libraries' )
    away = File.join( @dir, 'home' )
    source = source_from( away, root: gloo )
    assert_equal gloo, source.gloo
    assert_equal libs, source.libs
  end

  # The gem has gloo.gemspec in it, but no tests.
  def test_the_installed_gem_is_not_the_source
    write( 'gems/gloo-7.9/gloo.gemspec' )
    gem = File.join( @dir, 'gems', 'gloo-7.9' )
    assert_nil source_from( gem, root: gem ).gloo
  end

  def test_the_gems_folder_is_not_the_libraries
    write( 'gems/gloo-web-1.10/gloo-web.gemspec' )
    assert_nil source_from( File.join( @dir, 'gems' ) ).libs
  end

  def test_settings_come_first
    make_gloo( 'dev/gloo' )
    gloo = make_gloo( 'elsewhere/gloo' )
    libs = make_libs( 'far/libs' )
    write_config( "goo:\n  gloo_path: #{gloo}\n  libs_path: #{libs}\n" )
    source = source_from( File.join( @dir, 'dev' ) )
    assert_equal gloo, source.gloo
    assert_equal libs, source.libs
    assert_empty source.problems
  end

  def test_the_libraries_are_looked_for_near_a_gloo_that_is_set
    gloo = make_gloo( 'elsewhere/gloo' )
    libs = make_libs( 'elsewhere/gloo_core_libraries' )
    write_config( "goo:\n  gloo_path: #{gloo}\n" )
    assert_equal libs, source_from( @home ).libs
  end

  def test_a_setting_that_is_wrong_is_reported_and_goo_looks
    gloo = make_gloo( 'dev/gloo' )
    write_config( "goo:\n  gloo_path: #{@dir}/gone\n" )
    source = source_from( gloo )
    assert_equal gloo, source.gloo
    assert_equal 1, source.problems.count
    assert_match( %r{gloo_path in .*goo\.yml is .*/gone, which isn't the gloo source}, source.problems.first )
  end

  def test_extensions
    ext = File.join( @home, 'extensions' )
    FileUtils.mkdir_p( ext )
    assert_equal ext, source_from( @dir ).extensions

    other = File.dirname( write( 'my_ext/a.txt' ) )
    write_config( "goo:\n  extensions_path: #{other}\n" )
    assert_equal other, source_from( @dir ).extensions
  end

end
