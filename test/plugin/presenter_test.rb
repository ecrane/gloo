require 'test_helper'

#
# A fake presenter library (as gloo-web would be): its Init class says
# it's a presenter, and notes when it registers.
#
class FakeWebInit < Gloo::Plugin::Base

  class << self
    attr_accessor :registered
  end

  #
  # A presenter.
  #
  def self.presenter?
    return true
  end

  #
  # Note that it registered.
  #
  def register( _callback )
    self.class.registered = true
  end

end

#
# A second fake presenter (as gloo-cli would be).
#
class FakeCliInit < FakeWebInit
end

#
# A fake library that isn't a presenter (as gloo-md).
#
class FakeMdInit < Gloo::Plugin::Base

  #
  # Nothing to register.
  #
  def register( _callback ); end

end

#
# One presenter per app: web, cli and desktop can't be loaded together.
#
class PresenterTest < BaseEngineTest

  def setup
    super
    @libs = @engine.lib_manager
    # The fake libraries are already here: no gem to require.
    @libs.define_singleton_method( :require_gem ) { |_name| }
    FakeWebInit.registered = false
    FakeCliInit.registered = false
  end

  def test_a_library_is_not_a_presenter_by_default
    refute Gloo::Plugin::Base.presenter?
    refute FakeMdInit.presenter?
  end

  def test_loading_a_presenter_notes_it
    assert_nil @libs.presenter
    @libs.load_lib 'fake_web'
    assert_equal 'fake_web', @libs.presenter
    assert FakeWebInit.registered
  end

  def test_a_second_presenter_is_an_error
    @libs.load_lib 'fake_web'
    errors = capture_errors { @libs.load_lib 'fake_cli' }
    assert_equal [ 'Could not load lib fake_cli: lib fake_web is already loaded, ' \
                   'and an app can use only one of web, cli and desktop.' ], errors
    assert_equal false, @engine.heap.it.value
  end

  def test_a_refused_presenter_registers_nothing_and_isnt_loaded
    @libs.load_lib 'fake_web'
    capture_errors { @libs.load_lib 'fake_cli' }
    refute FakeCliInit.registered
    refute @libs.loaded_libraries.key?( 'fake_cli' )
    assert_equal 'fake_web', @libs.presenter
  end

  def test_loading_the_same_presenter_again_is_fine
    @libs.load_lib 'fake_web'
    errors = capture_errors { @libs.load_lib 'fake_web' }
    assert_empty errors
  end

  def test_other_libraries_load_alongside_a_presenter
    @libs.load_lib 'fake_web'
    errors = capture_errors { @libs.load_lib 'fake_md' }
    assert_empty errors
    assert @libs.loaded_libraries.key?( 'fake_md' )
    assert_equal 'fake_web', @libs.presenter
  end

  def test_unloading_the_presenter_lets_another_load
    @libs.load_lib 'fake_web'
    assert @libs.unload_lib( 'fake_web' )
    assert_nil @libs.presenter
    errors = capture_errors { @libs.load_lib 'fake_cli' }
    assert_empty errors
    assert_equal 'fake_cli', @libs.presenter
  end

  def test_a_session_reset_lets_another_load
    @libs.load_lib 'fake_web'
    @engine.reset_session
    errors = capture_errors { @libs.load_lib 'fake_cli' }
    assert_empty errors
  end

  def test_through_the_load_verb
    @libs.load_lib 'fake_web'
    errors = capture_errors { @engine.parser.run 'load lib fake_cli' }
    assert_equal 1, errors.size
    assert @engine.error?
  end

end
