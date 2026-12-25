require 'test_helper'
require 'tmpdir'

#
# App logs: an app's own log statements go to {code}.log and
# {code}.error.log; everything else gloo logs stays in gloo's files.
#
class AppLogTest < BaseEngineTest

  def setup
    super
    @dir = Dir.mktmpdir
    dir = @dir
    @engine.settings.define_singleton_method( :log_path ) { dir }
    @engine.log.create_loggers
    @engine.log.quiet = true
  end

  def teardown
    FileUtils.remove_entry( @dir )
  end

  # ---------------------------------------------------------------------
  #    Where the log verb writes
  # ---------------------------------------------------------------------

  def test_in_a_running_app_log_writes_to_the_apps_file
    start_app( 'svt' )
    @engine.parser.run "log 'hello from svt' as info"
    assert_includes read( 'svt.log' ), 'hello from svt'
    refute_includes read( 'gloo.log' ), 'hello from svt'
  end

  def test_errors_and_warnings_go_to_both_app_files
    start_app( 'svt' )
    @engine.parser.run "log 'a warning' as warn"
    @engine.parser.run "log 'an error' as error"
    @engine.parser.run "log 'just info' as info"
    assert_includes read( 'svt.log' ), 'a warning'
    assert_includes read( 'svt.log' ), 'an error'
    assert_includes read( 'svt.error.log' ), 'a warning'
    assert_includes read( 'svt.error.log' ), 'an error'
    refute_includes read( 'svt.error.log' ), 'just info'
    refute_includes read( 'error.log' ), 'an error'
  end

  def test_app_errors_and_warnings_are_still_counted
    start_app( 'svt' )
    @engine.parser.run "log 'a warning' as warn"
    @engine.parser.run "log 'an error' as error"
    assert_equal 1, @engine.log.warning_count
    assert_equal 1, @engine.log.error_count
  end

  def test_before_the_app_starts_log_writes_to_gloos_file
    @engine.parser.run "log 'loading' as info"
    assert_includes read( 'gloo.log' ), 'loading'
    refute File.exist?( path( 'svt.log' ) )
  end

  def test_with_no_code_log_writes_to_gloos_file
    start_app( nil )
    @engine.parser.run "log 'no code' as info"
    assert_includes read( 'gloo.log' ), 'no code'
  end

  def test_after_the_app_ends_log_still_writes_to_the_apps_file
    start_app( 'svt' )
    @engine.stop_running_app
    @engine.parser.run "log 'after' as info"
    @engine.stop_running_app
    @engine.parser.run "log 'later' as info"
    assert_includes read( 'svt.log' ), 'after'
    assert_includes read( 'svt.log' ), 'later'
    refute_includes read( 'gloo.log' ), 'after'
  end

  def test_on_quit_logs_to_the_apps_file
    @engine.parser.run 'create on_quit as script : "log \'app quit\' as info"'
    start_app( 'svt' )
    @engine.quit
    assert_includes read( 'svt.log' ), 'app quit'
    refute_includes read( 'gloo.log' ), 'app quit'
    assert_includes read( 'gloo.log' ), 'Gloo engine is quitting'
  end

  def test_what_an_app_logs_as_it_stops_is_in_its_file
    start_app( 'svt' )
    engine = @engine
    @engine.running_app.obj.define_singleton_method( :stop ) { engine.parser.run "log 'on stop' as info" }
    @engine.stop_running_app
    assert_includes read( 'svt.log' ), 'on stop'
  end

  def test_the_next_app_has_its_own_log
    start_app( 'svt' )
    @engine.stop_running_app
    @engine.heap.unload @engine.heap.root.find_child( 'app' )
    start_app( 'other' )
    @engine.parser.run "log 'second' as info"
    assert_includes read( 'other.log' ), 'second'
    refute_includes read( 'svt.log' ), 'second' if File.exist?( path( 'svt.log' ) )
  end

  def test_starting_over_logs_to_gloos_file_again
    start_app( 'svt' )
    @engine.reset_state
    @engine.parser.run "log 'loading again' as info"
    assert_includes read( 'gloo.log' ), 'loading again'
  end

  def test_the_code_comes_from_the_app_folder_when_blank
    @engine.args.instance_variable_set( :@app_path, '/apps/dev' )
    start_app( '' )
    @engine.parser.run "log 'from dev' as info"
    assert_includes read( 'dev.log' ), 'from dev'
  ensure
    @engine.args.instance_variable_set( :@app_path, nil )
  end

  # ---------------------------------------------------------------------
  #    What stays in gloo's files
  # ---------------------------------------------------------------------

  def test_gloos_own_errors_stay_in_gloos_files
    start_app( 'svt' )
    @engine.parser.run 'show no.such.thing'
    assert_includes read( 'error.log' ), 'no.such.thing'
    refute File.exist?( path( 'svt.error.log' ) ) && read( 'svt.error.log' ).include?( 'no.such.thing' )
  end

  def test_a_throw_stays_in_gloos_files
    start_app( 'svt' )
    @engine.parser.run 'throw "thrown by the app"'
    assert_includes read( 'error.log' ), 'thrown by the app'
    refute File.exist?( path( 'svt.error.log' ) ) && read( 'svt.error.log' ).include?( 'thrown by the app' )
  end

  # ---------------------------------------------------------------------
  #    Debug, clearing, file names
  # ---------------------------------------------------------------------

  def test_debug_lines_need_the_debug_setting_as_gloos_do
    start_app( 'svt' )
    @engine.log.instance_variable_set( :@debug, false )
    @engine.parser.run "log 'quiet debug'"
    refute File.exist?( path( 'svt.log' ) ) && read( 'svt.log' ).include?( 'quiet debug' )
    @engine.log.instance_variable_set( :@debug, true )
    @engine.parser.run "log 'loud debug'"
    assert_includes read( 'svt.log' ), 'loud debug'
  end

  def test_log_clear_in_an_app_clears_only_its_files
    @engine.log.error 'gloo line'
    start_app( 'svt' )
    @engine.parser.run "log 'old' as error"
    @engine.parser.run 'log clear'
    refute_includes read( 'svt.log' ), 'old'
    refute_includes read( 'svt.error.log' ), 'old'
    assert_includes read( 'gloo.log' ), 'gloo line'
    assert_includes read( 'error.log' ), 'gloo line'
    @engine.parser.run "log 'new' as info"
    assert_includes read( 'svt.log' ), 'new'
  end

  def test_log_clear_outside_an_app_clears_gloos_files
    @engine.log.error 'gloo line'
    @engine.parser.run 'log clear'
    refute_includes read( 'gloo.log' ), 'gloo line'
    refute_includes read( 'error.log' ), 'gloo line'
  end

  def test_log_clear_in_an_app_closes_its_old_files
    start_app( 'svt' )
    @engine.parser.run "log 'old' as error"
    old = @engine.log.send( :app_loggers, 'svt' )
    @engine.parser.run 'log clear'
    old.each { |l| assert closed?( l ) }
  end

  def test_log_clear_outside_an_app_closes_gloos_old_files
    old = %i[@logger @error].map { |v| @engine.log.instance_variable_get( v ) }
    @engine.parser.run 'log clear'
    old.each { |l| assert closed?( l ) }
    @engine.log.error 'after'
    assert_includes read( 'error.log' ), 'after'
  end

  def test_a_code_cant_reach_outside_the_logs_folder
    assert_equal File.join( @dir, '.._x.log' ), @engine.log.app_log_file( '../x' )
  end

  private

  #
  # Is the logger's file closed?
  #
  def closed?( logger )
    return logger.instance_variable_get( :@logdev ).dev.closed?
  end

  #
  # Start an app object with the given code child (nil: none).
  #
  def start_app( code )
    o = @engine.factory.create_can( 'app', @engine.heap.root )
    o.extend( Gloo::Core::AppObj )
    @engine.factory.create_string( 'code', code, o ) unless code.nil?
    o.define_singleton_method( :app_kind ) { 'cli' }
    o.define_singleton_method( :start ) {}
    o.define_singleton_method( :stop ) {}
    @engine.start_running_app( o )
  end

  #
  # A file in the logs folder.
  #
  def path( name )
    return File.join( @dir, name )
  end

  #
  # What a file in the logs folder holds ('' if it isn't there).
  #
  def read( name )
    return File.exist?( path( name ) ) ? File.read( path( name ) ) : ''
  end

end
