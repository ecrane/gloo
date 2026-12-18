require 'test_helper'
require 'tmpdir'

class HistoryTest < BaseTest

  # Reline's history belongs to the whole process: start each test with
  # it empty, and put back what was there.
  def setup
    @saved = Reline::HISTORY.to_a
    Reline::HISTORY.clear
    @root = Dir.mktmpdir
    @engines = []
  end

  def teardown
    @engines.each( &:stop_running )
    FileUtils.remove_entry( @root )
    Reline::HISTORY.clear
    Reline::HISTORY.push( *@saved )
  end

  # ---------------------------------------------------------------------
  #    The History class
  # ---------------------------------------------------------------------

  def test_nothing_is_read_or_written_when_off
    engine = start_engine( "  save_history: false\n" )
    write_file( engine, "show 1\n" )
    history = Gloo::App::History.new( engine )
    history.load
    history.add( 'show 2' )
    assert_empty Reline::HISTORY.to_a
    assert_equal "show 1\n", File.read( engine.settings.history_file )
  end

  def test_off_when_the_setting_is_absent
    engine = start_engine( '' )
    Gloo::App::History.new( engine ).add( 'show 1' )
    refute File.exist?( engine.settings.history_file )
  end

  def test_commands_come_back_in_a_new_session
    engine = start_engine
    first = Gloo::App::History.new( engine )
    first.load
    first.add( 'show 1' )
    first.add( 'show 2' )
    Gloo::App::History.new( engine ).load
    assert_equal [ 'show 1', 'show 2' ], Reline::HISTORY.to_a
  end

  def test_file_is_readable_only_by_its_owner
    skip 'no file modes on Windows' if Gem.win_platform?
    engine = start_engine
    Gloo::App::History.new( engine ).add( 'show 1' )
    assert_equal 0o600, File.stat( engine.settings.history_file ).mode & 0o777
  end

  def test_blank_lines_and_leading_space_are_not_saved
    engine = start_engine
    history = Gloo::App::History.new( engine )
    [ '', '   ', " put 'secret' into x", 'show 1' ].each { |c| history.add( c ) }
    assert_equal "show 1\n", File.read( engine.settings.history_file )
  end

  def test_a_command_of_more_than_one_line_is_not_saved
    engine = start_engine
    Gloo::App::History.new( engine ).add( "show 1\nshow 2" )
    refute File.exist?( engine.settings.history_file )
  end

  def test_a_command_entered_again_moves_to_the_end_of_the_file
    engine = start_engine
    history = Gloo::App::History.new( engine )
    [ 'show 1', 'show 1', 'show 2', 'show 3', 'show 1' ].each { |c| history.add( c ) }
    assert_equal "show 2\nshow 3\nshow 1\n", File.read( engine.settings.history_file )
    assert_equal [ 'gloo.history', 'gloo.yml' ], Dir.children( engine.settings.config_path ).sort
  end

  def test_only_exact_matches_are_duplicates
    engine = start_engine
    history = Gloo::App::History.new( engine )
    [ 'show a', 'show A', 'show  a', 'show a.b' ].each { |c| history.add( c ) }
    assert_equal 4, File.readlines( engine.settings.history_file ).size
  end

  def test_a_duplicate_saved_by_another_session_is_moved
    engine = start_engine
    history = Gloo::App::History.new( engine )
    history.add( 'show 1' )
    Gloo::App::History.new( engine ).add( 'show 2' )
    history.add( 'show 1' )
    assert_equal "show 2\nshow 1\n", File.read( engine.settings.history_file )
  end

  def test_load_removes_duplicates_keeping_the_newest
    engine = start_engine
    write_file( engine, "a\nb\na\nc\nc\nb\n" )
    Gloo::App::History.new( engine ).load
    assert_equal %w[a c b], Reline::HISTORY.to_a
    assert_equal "a\nc\nb\n", File.read( engine.settings.history_file )
  end

  def test_duplicates_are_removed_before_trimming
    engine = start_engine( "  save_history: true\n  history_size: 3\n" )
    write_file( engine, "a\nb\nc\nc\nc\n" )
    Gloo::App::History.new( engine ).load
    assert_equal %w[a b c], Reline::HISTORY.to_a
  end

  def test_a_line_typed_before_load_is_not_listed_twice
    engine = start_engine
    write_file( engine, "yes\nshow 1\n" )
    Reline::HISTORY << 'yes'
    Gloo::App::History.new( engine ).load
    assert_equal [ 'show 1', 'yes' ], Reline::HISTORY.to_a
  end

  def test_the_session_history_has_no_duplicates_at_the_prompt
    engine = start_engine
    write_file( engine, "show 1\nshow 2\n" )
    run_prompt( engine, 'show 1', ' show 3', 'show 2', ' show 3', as_reline: true )
    assert_equal [ 'show 1', 'show 2', ' show 3' ], Reline::HISTORY.to_a
    assert_equal "show 1\nshow 2\n", File.read( engine.settings.history_file )
  end

  def test_the_session_history_is_left_alone_when_off
    engine = start_engine( '' )
    run_prompt( engine, 'show 1', 'show 1', as_reline: true )
    assert_equal [ 'show 1', 'show 1' ], Reline::HISTORY.to_a
  end

  def test_a_repeat_of_the_last_saved_command_is_not_added_after_load
    engine = start_engine
    write_file( engine, "show 1\n" )
    history = Gloo::App::History.new( engine )
    history.load
    history.add( 'show 1' )
    assert_equal "show 1\n", File.read( engine.settings.history_file )
  end

  def test_load_trims_to_history_size
    engine = start_engine( "  save_history: true\n  history_size: 2\n" )
    write_file( engine, "one\ntwo\n\nthree\n" )
    Gloo::App::History.new( engine ).load
    assert_equal [ 'two', 'three' ], Reline::HISTORY.to_a
    assert_equal "two\nthree\n", File.read( engine.settings.history_file )
    assert_equal [ 'gloo.history', 'gloo.yml' ], Dir.children( engine.settings.config_path ).sort
  end

  def test_trimming_keeps_a_linked_file_a_link
    skip 'symlinks need privileges on Windows' if Gem.win_platform?
    engine = start_engine( "  save_history: true\n  history_size: 1\n" )
    real = File.join( @root, 'elsewhere' )
    File.write( real, "one\ntwo\n" )
    File.symlink( real, engine.settings.history_file )
    Gloo::App::History.new( engine ).load
    assert File.symlink?( engine.settings.history_file )
    assert_equal "two\n", File.read( real )
  end

  def test_load_only_happens_once
    engine = start_engine
    write_file( engine, "show 1\n" )
    history = Gloo::App::History.new( engine )
    history.load
    history.load
    assert_equal [ 'show 1' ], Reline::HISTORY.to_a
  end

  def test_saved_commands_go_before_this_sessions_lines
    engine = start_engine
    write_file( engine, "old\n" )
    Reline::HISTORY << 'answered in the start file'
    Gloo::App::History.new( engine ).load
    assert_equal [ 'old', 'answered in the start file' ], Reline::HISTORY.to_a
  end

  def test_non_ascii_text_round_trips
    engine = start_engine
    Gloo::App::History.new( engine ).add( "show 'café ✓'" )
    # As it arrives when the locale isn't UTF-8.
    Gloo::App::History.new( engine ).add( "show 'naïve'".b )
    assert_equal "show 'café ✓'\nshow 'naïve'\n",
                 File.read( engine.settings.history_file, encoding: 'UTF-8' )
    Gloo::App::History.new( engine ).load
    assert_equal 2, Reline::HISTORY.size
  end

  def test_bad_bytes_in_the_file_do_not_stop_loading
    engine = start_engine
    File.binwrite( engine.settings.history_file, "bad \xFF byte\nshow 1\n".b )
    Gloo::App::History.new( engine ).load
    assert_equal 'show 1', Reline::HISTORY.to_a.last
    assert_equal 2, Reline::HISTORY.size
  end

  # A folder where the file should be can't be read or written.
  def test_a_file_problem_warns_once_and_carries_on
    engine = start_engine
    Dir.mkdir( engine.settings.history_file )
    history = Gloo::App::History.new( engine )
    warnings = []
    engine.log.define_singleton_method( :warn ) { |msg| warnings << msg }
    history.load
    history.add( 'show 1' )
    history.add( 'show 2' )
    assert_equal 1, warnings.size
    assert_match( /Command history won't be saved/, warnings.first )
    refute engine.run_failed?
  end

  # ---------------------------------------------------------------------
  #    At the gloo prompt
  # ---------------------------------------------------------------------

  def test_commands_typed_at_the_prompt_are_saved
    engine = start_engine
    run_prompt( engine, 'create n as int : 1', " put 2 into n", 'show n' )
    assert_equal "create n as int : 1\nshow n\n", File.read( engine.settings.history_file )
    assert_equal 2, engine.heap.root.find_child( 'n' ).value
  end

  def test_quit_is_saved
    engine = start_engine
    run_prompt( engine, 'quit' )
    assert_equal "quit\n", File.read( engine.settings.history_file )
  end

  def test_the_prompt_loads_the_saved_commands
    engine = start_engine
    write_file( engine, "show 1\n" )
    run_prompt( engine )
    assert_equal [ 'show 1' ], Reline::HISTORY.to_a
  end

  def test_piped_input_neither_loads_nor_saves
    engine = start_engine
    write_file( engine, "show 1\n" )
    run_prompt( engine, 'show 2', terminal: false )
    assert_empty Reline::HISTORY.to_a
    assert_equal "show 1\n", File.read( engine.settings.history_file )
  end

  # A core library's prompt (an ask, a shell) reads through Prompt.
  def test_lines_read_at_other_prompts_are_not_saved
    engine = start_engine
    real = Reline.method( :readline )
    Reline.define_singleton_method( :readline ) { |*| 'my password' }
    begin
      engine.platform.prompt.ask( 'Password?' )
      engine.platform.prompt.read_line( 'cli> ' )
    ensure
      Reline.define_singleton_method( :readline, real )
    end
    refute File.exist?( engine.settings.history_file )
  end

  # Reload restarts the engine, which can come back to the prompt.
  def test_a_restart_does_not_load_twice
    engine = start_engine
    write_file( engine, "show 1\n" )
    run_prompt( engine )
    engine.reset_state
    engine.instance_variable_set( :@running, true )
    run_prompt( engine )
    assert_equal [ 'show 1' ], Reline::HISTORY.to_a
  end

  private

  #
  # Start an engine whose gloo home is in the scratch folder, with the
  # given history lines in its gloo.yml.
  #
  def start_engine( yml = "  save_history: true\n" )
    user_root = File.join( @root, 'gloo' )
    FileUtils.mkdir_p( File.join( user_root, 'config' ) )
    File.write( File.join( user_root, 'config', 'gloo.yml' ),
                "gloo:\n  debug: false\n#{yml}" )
    engine = Gloo::App::Engine.new(
      Gloo::App::EngineContext.new( [ '--quiet' ], nil, nil, user_root ) )
    engine.log.quiet = true
    engine.start
    @engines << engine
    return engine
  end

  #
  # Write the given text as the history file.
  #
  def write_file( engine, text )
    File.write( engine.settings.history_file, text )
  end

  #
  # Run the gloo prompt's loop with the given lines typed at it, then
  # the end of input. With as_reline, each line is added to Reline's
  # history as it's typed, as Reline does.
  #
  def run_prompt( engine, *lines, terminal: true, as_reline: false )
    engine.define_singleton_method( :interactive? ) { terminal }
    engine.platform.prompt.define_singleton_method( :ask ) do |*|
      line = lines.shift
      Reline::HISTORY << line if as_reline && line
      line
    end
    capture_io { engine.loop }
  end

end
