require 'test_helper'
require 'tmpdir'

#
# App settings: ~/gloo/config/{code}.settings.gloo, then
# {code}.private.gloo, applied as overrides when the app object starts.
#
class AppSettingsTest < BaseEngineTest

  def setup
    super
    @dir = Dir.mktmpdir
    dir = @dir
    @engine.settings.define_singleton_method( :config_path ) { dir }
  end

  def teardown
    FileUtils.remove_entry( @dir )
  end

  def test_the_file_is_named_by_the_code
    assert_equal File.join( @dir, 'svt.settings.gloo' ),
                 Gloo::App::AppSettings.new( @engine, 'svt' ).file
  end

  def test_the_private_file_is_named_by_the_code
    assert_equal File.join( @dir, 'svt.private.gloo' ),
                 Gloo::App::AppSettings.new( @engine, 'svt' ).file( 'private' )
  end

  def test_a_private_file_on_its_own_is_applied
    @engine.parser.run 'create TOKEN as string : ""'
    write_settings( 'svt', "TOKEN [string] : secret\n", 'private' )
    start_app( 'svt' )
    assert_equal 'secret', value_of( 'TOKEN' )
  end

  def test_read_gives_the_file_without_touching_the_heap
    write_settings( 'svt', "a [can] :\n  b [int] : 2\n" )
    settings = Gloo::App::AppSettings.new( @engine, 'svt' )
    heap = @engine.heap
    root = settings.read( settings.file )
    assert_equal 2, root.find_child( 'a' ).find_child( 'b' ).value
    assert_same heap, @engine.heap
    assert_nil @engine.heap.root.find_child( 'a' )
  end

  def test_both_files_are_applied_and_private_wins
    @engine.parser.run 'create a as int : 1'
    @engine.parser.run 'create b as int : 1'
    @engine.parser.run 'create c as int : 1'
    write_settings( 'svt', "a : 2\nb : 2\n" )
    write_settings( 'svt', "b : 3\nc : 3\n", 'private' )
    start_app( 'svt' )
    assert_equal [ 2, 3, 3 ], %w[a b c].map { |n| value_of( n ) }
  end

  def test_a_warning_names_the_private_file
    write_settings( 'svt', "NOT_IN_APP [int] : 5\n", 'private' )
    warnings = capture_warnings { start_app( 'svt' ) }
    assert_equal [ "Setting 'NOT_IN_APP' in svt.private.gloo isn't in the app; it was ignored." ], warnings
  end

  def test_a_setting_overrides_the_apps_default
    @engine.parser.run 'create ROTATE_SECONDS as int : 900'
    write_settings( 'svt', "ROTATE_SECONDS [int] : 600\n" )
    start_app( 'svt' )
    assert_equal 600, value_of( 'ROTATE_SECONDS' )
  end

  def test_the_value_is_converted_by_the_apps_object
    @engine.parser.run 'create n as int : 1'
    write_settings( 'svt', "n : 42\n" )
    start_app( 'svt' )
    assert_equal 42, value_of( 'n' )
  end

  def test_a_nested_setting
    @engine.parser.run 'create app as can'
    @engine.parser.run 'create app.consts as can'
    @engine.parser.run 'create app.consts.title as string : "Default"'
    write_settings( 'svt', "app [can] :\n  consts [can] :\n    title [string] : Mine\n" )
    start_app( 'svt' )
    assert_equal 'Mine', value_of( 'app.consts.title' )
  end

  def test_a_setting_the_app_does_not_have_warns_and_creates_nothing
    write_settings( 'svt', "NOT_IN_APP [int] : 5\n" )
    warnings = capture_warnings { start_app( 'svt' ) }
    assert_equal [ "Setting 'NOT_IN_APP' in svt.settings.gloo isn't in the app; it was ignored." ], warnings
    assert_nil @engine.heap.root.find_child( 'NOT_IN_APP' )
  end

  def test_no_file_changes_nothing
    @engine.parser.run 'create n as int : 1'
    warnings = capture_warnings { start_app( 'svt' ) }
    assert_empty warnings
    assert_equal 1, value_of( 'n' )
  end

  def test_no_code_reads_no_file
    @engine.parser.run 'create n as int : 1'
    write_settings( '', "n : 2\n" )
    start_app( nil )
    assert_equal 1, value_of( 'n' )
  end

  def test_another_apps_settings_are_not_applied
    @engine.parser.run 'create n as int : 1'
    write_settings( 'dev', "n : 2\n" )
    start_app( 'svt' )
    assert_equal 1, value_of( 'n' )
  end

  def test_the_settings_file_does_not_stay_in_the_heap
    @engine.parser.run 'create n as int : 1'
    write_settings( 'svt', "n : 2\nextra [can] :\n  x : 1\n" )
    capture_warnings { start_app( 'svt' ) }
    assert_nil @engine.heap.root.find_child( 'extra' )
    assert_equal %w[n app], @engine.heap.root.children.map( &:name )
  end

  def test_scripts_in_the_settings_file_do_not_run
    @engine.parser.run 'create n as int : 1'
    write_settings( 'svt', "n : 2\non_load [script] : put 99 into n\n" )
    capture_warnings { start_app( 'svt' ) }
    assert_equal 2, value_of( 'n' )
  end

  def test_applied_before_the_app_starts
    @engine.parser.run 'create n as int : 1'
    write_settings( 'svt', "n : 7\n" )
    seen = nil
    start_app( 'svt' ) { seen = value_of( 'n' ) }
    assert_equal 7, seen
  end

  def test_applying_settings_is_not_announced
    # Before start there are no controls to update: the app builds them
    # from the current values when it starts.
    @engine.parser.run 'create n as int : 1'
    write_settings( 'svt', "n : 7\n" )
    heard = []
    start_app( 'svt', listen: heard )
    assert_empty heard
    assert_equal 7, value_of( 'n' )
  end

  def test_the_code_comes_from_the_app_folder_when_blank
    @engine.parser.run 'create n as int : 1'
    write_settings( 'dev', "n : 3\n" )
    @engine.args.instance_variable_set( :@app_path, '/apps/dev' )
    start_app( '' )
    assert_equal 3, value_of( 'n' )
  ensure
    @engine.args.instance_variable_set( :@app_path, nil )
  end

  private

  #
  # Write a settings file for a code: settings, or private.
  #
  def write_settings( code, text, kind = 'settings' )
    File.write( File.join( @dir, "#{code}.#{kind}.gloo" ), text )
  end

  #
  # Start an app object with the given code child (nil: none). The
  # block, if any, runs as its start. listen: an array to note the
  # value changes it hears.
  #
  def start_app( code, listen: nil, &on_start )
    o = @engine.factory.create_can( 'app', @engine.heap.root )
    o.extend( Gloo::Core::AppObj )
    @engine.factory.create_string( 'code', code, o ) unless code.nil?
    o.define_singleton_method( :app_kind ) { 'cli' }
    o.define_singleton_method( :start ) { on_start&.call }
    o.define_singleton_method( :stop ) {}
    o.define_singleton_method( :value_changed ) { |c| listen << c } if listen
    @engine.start_running_app( o )
  end

  #
  # The value of the object at a path.
  #
  def value_of( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve.value
  end

end
