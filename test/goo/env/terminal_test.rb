require_relative '../goo_test_helper'

class GooTerminalTest < GooTest

  def test_which_setting_wins
    assert Goo::Terminal.utf8?( { 'LANG' => 'en_US.UTF-8' } )
    assert Goo::Terminal.utf8?( { 'LANG' => 'C', 'LC_CTYPE' => 'C.utf8' } )
    refute Goo::Terminal.utf8?( { 'LANG' => 'en_US.UTF-8', 'LC_ALL' => 'C' } )
    refute Goo::Terminal.utf8?( {} )
  end

  def test_the_setting_to_change_is_the_one_that_wins
    assert_equal %w[LANG], Goo::Terminal.utf8( {} ).keys
    assert_equal %w[LC_ALL], Goo::Terminal.utf8( { 'LC_ALL' => 'C', 'LANG' => 'C' } ).keys
  end

  def test_a_locale_the_machine_has
    assert_equal 'C.UTF-8', Goo::Terminal.locale_in( "C\nC.utf8\nPOSIX\n" )
    assert_equal 'en_US.UTF-8', Goo::Terminal.locale_in( "C\nen_US.utf8\n" )
    assert_equal 'en_US.UTF-8', Goo::Terminal.locale_in( '' )
  end

  # In a container, the user can be a number with no name.
  def test_a_user_with_no_name
    assert_equal '987654', Goo::Terminal.user( 987_654 )
    refute_empty Goo::Terminal.user
  end

end
