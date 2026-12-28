require 'test_helper'

class RunningAppTest < BaseEngineTest

  # ---------------------------------------------------------------------
  #    The interpreter, until an app object starts
  # ---------------------------------------------------------------------

  def test_a_new_engine_has_the_interpreter_as_running_app
    o = Gloo::App::Engine.new( default_context )
    assert o.running_app
    refute o.running_app.app?
    refute o.app_running?
    refute o.web_app_running?
  end

  def test_the_interpreter
    app = @engine.running_app
    assert_nil app.obj
    assert_equal 'interpreter', app.kind
    refute app.web?
  end

  def test_the_interpreter_has_the_app_folder_code
    assert_nil @engine.running_app.code
    @engine.args.instance_variable_set( :@app_path, '/apps/dev' )
    assert_equal 'dev', @engine.running_app.code
  ensure
    @engine.args.instance_variable_set( :@app_path, nil )
  end

  def test_starting_and_stopping_the_interpreter_does_nothing
    @engine.running_app.start
    @engine.running_app.stop
    refute @engine.app_running?
  end

  def test_the_interpreter_keeps_db_time
    @engine.running_app.add_db_time 5
    assert_equal 5, @engine.running_app.db_time
  end

  def test_the_interpreter_makes_no_table_renderer
    assert_nil @engine.running_app.create_table_renderer
  end

  def test_the_interpreter_takes_no_command
    refute @engine.running_app.takes_command?
  end

  # ---------------------------------------------------------------------
  #    An app object
  # ---------------------------------------------------------------------

  def test_only_a_cli_app_takes_a_command
    app = make_app
    assert Gloo::App::RunningApp.new( app, @engine ).takes_command?

    app.define_singleton_method( :app_kind ) { 'desktop' }
    refute Gloo::App::RunningApp.new( app, @engine ).takes_command?
  end

  def test_an_app_object_becomes_the_running_app
    app = make_app
    @engine.start_running_app( app )
    assert @engine.app_running?
    assert_same app, @engine.running_app.obj
    assert_equal 'cli', @engine.running_app.kind
    assert_equal 'svt', @engine.running_app.code
    refute @engine.web_app_running?
  end

  def test_stopping_brings_back_the_interpreter
    @engine.start_running_app( make_app )
    @engine.stop_running_app
    refute @engine.app_running?
    assert_equal 'interpreter', @engine.running_app.kind
  end

  def test_an_app_that_stops_itself_while_stopping
    app = make_app
    # Like gloo-web's server: its stop stops the running app too.
    app.define_singleton_method( :stop ) { @engine.stop_running_app }
    @engine.start_running_app( app )
    @engine.stop_running_app
    refute @engine.app_running?
  end

  def test_reset_state_brings_back_the_interpreter
    @engine.start_running_app( make_app )
    @engine.reset_state
    refute @engine.app_running?
  end

  def test_an_app_object_without_app_obj_is_kind_app
    o = @engine.factory.create_can( 'svr', @engine.heap.root )
    o.define_singleton_method( :start ) {}
    o.define_singleton_method( :stop ) {}
    @engine.start_running_app( o )
    assert_equal 'app', @engine.running_app.kind
    assert @engine.app_running?
  end

  def test_an_app_that_renders_is_a_web_app
    o = make_app
    o.define_singleton_method( :embedded_renderer ) { nil }
    @engine.start_running_app( o )
    assert @engine.web_app_running?
  end

  # ---------------------------------------------------------------------
  #    Web things outside a web app
  # ---------------------------------------------------------------------

  def test_a_function_in_a_cli_app_returns_its_plain_result
    @engine.start_running_app( make_app )
    @engine.parser.run 'create f as ƒ :'
    f = @engine.heap.root.find_child( 'f' )
    f.find_child( 'on_invoke' ).set_value 'put "plain" into ^.result'
    @engine.parser.run 'invoke f'
    refute @engine.error?
    assert_equal 'plain', @engine.heap.it.value
  end

  def test_redirect_in_a_cli_app_is_an_error_not_a_crash
    @engine.start_running_app( make_app )
    @engine.parser.run 'create s as script : "redirect \'https://example.com\'"'
    errors = capture_errors { @engine.parser.run 'run s' }
    assert_equal 1, errors.size
  end

  def test_starting_is_logged_before_the_app_runs
    # An app's start can block for as long as it runs.
    events = []
    app = make_app
    app.define_singleton_method( :start ) { events << :running }
    log = @engine.log
    original = log.method( :debug )
    log.define_singleton_method( :debug ) do |msg, *rest|
      events << :logged if msg.to_s.include?( 'running app starting' )
      original.call( msg, *rest )
    end
    @engine.start_running_app( app )
    assert_equal %i[logged running], events
  ensure
    log.singleton_class.send( :remove_method, :debug ) if log&.singleton_methods&.include?( :debug )
  end

  private

  #
  # A CLI app object (not a gloo type, so the dictionary isn't changed).
  #
  def make_app
    o = @engine.factory.create_can( 'app', @engine.heap.root )
    o.extend( Gloo::Core::AppObj )
    @engine.factory.create_string 'code', 'svt', o
    o.define_singleton_method( :app_kind ) { 'cli' }
    o.define_singleton_method( :start ) {}
    o.define_singleton_method( :stop ) {}
    return o
  end

end
