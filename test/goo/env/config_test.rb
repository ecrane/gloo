require_relative '../goo_test_helper'

class GooConfigTest < GooTest

  def test_no_file_means_no_settings
    config = Goo::Config.new( @home )
    assert_nil config.path( 'gloo_path' )
    assert_nil config.problem
  end

  def test_goo_never_writes_the_file
    goo( 'version' )
    assert_empty Dir.children( @home )
  end

  def test_a_path_is_given_in_full
    write_config( "goo:\n  gloo_path: ~/src/gloo\n  libs_path:\n" )
    config = Goo::Config.new( @home )
    assert_equal File.join( Dir.home, 'src/gloo' ), config.path( 'gloo_path' )
    assert_nil config.path( 'libs_path' )
  end

  def test_an_empty_file_is_fine
    write_config( '' )
    assert_nil Goo::Config.new( @home ).problem
    write_config( "goo:\n" )
    assert_nil Goo::Config.new( @home ).problem
  end

  def test_a_file_that_cannot_be_read_is_reported_not_raised
    [ "goo: [", 'just words', "goo: words" ].each do |text|
      write_config( text )
      config = Goo::Config.new( @home )
      assert_match( /Could not use .*goo\.yml/, config.problem, text )
      assert_nil config.path( 'gloo_path' )
    end
  end

end
