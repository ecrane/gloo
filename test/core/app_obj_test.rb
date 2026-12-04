require 'test_helper'

class AppObjTest < BaseEngineTest

  def setup
    super
    @app = make_app( 'cli' )
  end

  # ---------------------------------------------------------------------
  #    Code and name
  # ---------------------------------------------------------------------

  def test_code_from_the_code_child
    @engine.factory.create_string 'code', 'svt', @app
    assert_equal 'svt', @app.app_code
  end

  def test_blank_code_is_the_app_folder_name
    @engine.factory.create_string 'code', '  ', @app
    with_app_folder( '/somewhere/apps/dev/' ) do
      assert_equal 'dev', @app.app_code
    end
  end

  def test_no_code_child_is_the_app_folder_name
    with_app_folder( '/somewhere/apps/svt' ) do
      assert_equal 'svt', @app.app_code
    end
  end

  def test_no_code_without_an_app_folder
    assert_nil @app.app_code
  end

  def test_name_from_the_name_child
    @engine.factory.create_string 'name', 'Service Tool', @app
    assert_equal 'Service Tool', @app.app_name
  end

  def test_blank_name_is_the_code
    @engine.factory.create_string 'code', 'svt', @app
    @engine.factory.create_string 'name', '', @app
    assert_equal 'svt', @app.app_name
  end

  def test_the_objects_own_name_is_unchanged
    @engine.factory.create_string 'name', 'Service Tool', @app
    assert_equal 'app', @app.name
  end

  def test_app_kind_must_be_given
    o = @engine.factory.create_can( 'other', @engine.heap.root )
    o.extend( Gloo::Core::AppObj )
    assert_raises( RuntimeError ) { o.app_kind }
  end

  # ---------------------------------------------------------------------
  #    The running app
  # ---------------------------------------------------------------------

  def test_start_as_running_app
    @app.start_as_running_app
    assert @app.running_app?
    assert @engine.app_running?
    assert_equal 1, @app.starts
  end

  def test_end_as_running_app
    @app.start_as_running_app
    @app.end_as_running_app
    refute @app.running_app?
    refute @engine.app_running?
    assert_equal 1, @app.stops
  end

  def test_end_does_nothing_unless_running
    @app.end_as_running_app
    assert_equal 0, @app.stops
  end

  def test_another_app_isnt_the_running_app
    @app.start_as_running_app
    refute make_app( 'desktop', 'other' ).running_app?
  end

  private

  #
  # An app object: a container with AppObj, that counts its starts and
  # stops. (Not a gloo type, so the dictionary isn't changed.)
  #
  def make_app( kind, name = 'app' )
    o = @engine.factory.create_can( name, @engine.heap.root )
    o.extend( Gloo::Core::AppObj )
    o.instance_variable_set( :@starts, 0 )
    o.instance_variable_set( :@stops, 0 )
    o.define_singleton_method( :app_kind ) { kind }
    o.define_singleton_method( :start ) { @starts += 1 }
    o.define_singleton_method( :stop ) { @stops += 1 }
    o.define_singleton_method( :starts ) { @starts }
    o.define_singleton_method( :stops ) { @stops }
    return o
  end

  #
  # Run the block as if gloo was run with --app {path}.
  #
  def with_app_folder( path )
    @engine.args.instance_variable_set( :@app_path, path )
    yield
  ensure
    @engine.args.instance_variable_set( :@app_path, nil )
  end

end
