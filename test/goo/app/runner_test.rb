require_relative '../goo_test_helper'

class GooRunnerTest < GooTest

  # A command to try the shared parts with.
  class Probe < Goo::Command
    VERB = 'probe'.freeze
    SUMMARY = 'Try things.'.freeze
    USAGE = [ 'goo probe {thing}' ].freeze
    OPTIONS = { '--fast' => 'Go faster.' }.freeze
    EQUIVALENT = [ 'rake probe' ].freeze
    NEEDS = %i[gloo_source libs_source].freeze

    # Fails, or is stopped, if asked to; otherwise shows what it was given.
    def run( words, options )
      raise Interrupt if words == [ 'stop' ]
      return 1 if words == [ 'fail' ]

      @out.show "#{words.join( ' ' )} #{options.join( ' ' )} #{noun?( words.first, 'lib' )}"
    end
  end

  #
  # Run the block with the probe as one of goo's commands.
  #
  def with_probe( &block )
    find = ->( verb ) { verb == 'probe' ? Probe : raise( Goo::Error, 'no such command' ) }
    Goo::Runner.stub( :command_named, find, &block )
  end

  def test_with_no_words_shows_the_commands
    status, out, err = goo
    assert_equal 0, status
    assert_empty err
    Goo::Runner::COMMANDS.each { |c| assert_match( /^  #{c::VERB} /, out ) }
    assert_equal out, goo( 'help' )[ 1 ]
    assert_equal out, goo( '--help' )[ 1 ]
  end

  def test_help_for_every_command
    Goo::Runner::COMMANDS.each do |c|
      status, out, = goo( 'help', c::VERB )
      assert_equal 0, status
      assert_includes out, c::SUMMARY
      assert_includes out, c::USAGE.first
    end
  end

  def test_help_shows_the_raw_commands
    assert_match( /Without goo\n  gloo --version/, goo( 'help', 'version' )[ 1 ] )
  end

  def test_version
    status, out, = goo( 'version', from: make_gloo( 'dev/gloo' ) )
    assert_equal 0, status
    assert_match( /goo +#{Regexp.escape( Goo.version )}/, out )
    assert_match( /Ruby +#{Regexp.escape( RUBY_VERSION )}/, out )
    assert_match( %r{gloo +#{@dir}/dev/gloo  9\.8}, out )
    assert_match( /libraries +not found/, out )
    assert_equal out, goo( '--version', from: File.join( @dir, 'dev/gloo' ) )[ 1 ]
  end

  def test_an_unknown_command
    status, out, err = goo( 'nope' )
    assert_equal 1, status
    assert_empty out
    assert_equal "goo has no 'nope' command. For the list: goo help\n", err
    assert_equal err, goo( 'help', 'nope' )[ 2 ]
  end

  def test_words_and_options_a_command_does_not_take
    status, _, err = goo( 'version', 'now' )
    assert_equal 1, status
    assert_match( /doesn't know what to do with: now/, err )

    status, _, err = goo( 'version', '--now' )
    assert_equal 1, status
    assert_match( /doesn't take --now/, err )
  end

  def test_what_a_command_needs_is_checked_first_and_all_reported
    with_probe do
      status, out, err = goo( 'probe', 'x' )
      assert_equal 1, status
      assert_empty out
      assert_match( /Could not run goo probe: the gloo source was not found/, err )
      assert_match( /Could not run goo probe: the core libraries' source was not found/, err )
    end
  end

  def test_a_command_gets_its_words_and_options
    dir = make_gloo( 'dev/gloo' )
    make_libs( 'dev/gloo_core_libraries' )
    with_probe do
      assert_equal [ 0, "libs web --fast true\n", '' ], goo( 'probe', 'libs', '--fast', 'web', from: dir )
      assert_equal "lib  true\n", goo( 'probe', 'lib', from: dir )[ 1 ]
      assert_equal 1, goo( 'probe', 'fail', from: dir ).first
    end
  end

  def test_ctrl_c
    dir = make_gloo( 'dev/gloo' )
    make_libs( 'dev/gloo_core_libraries' )
    with_probe do
      assert_equal [ 130, '', "Stopped by Ctrl-C\n" ], goo( 'probe', 'stop', from: dir )
    end
  end

  def test_a_bad_settings_file_is_reported_and_goo_carries_on
    write_config( 'goo: [' )
    status, out, err = goo( 'version' )
    assert_equal 0, status
    assert_match( /Ruby/, out )
    assert_match( /Could not use/, err )
  end

  def test_color_only_at_a_terminal
    out = StringIO.new
    refute_match( /\e/, Goo::Output.new( out ).paint( 'x', :title ) )

    out.define_singleton_method( :tty? ) { true }
    was = ENV.to_h.slice( 'NO_COLOR', 'TERM' )
    ENV[ 'TERM' ] = 'xterm'
    ENV.delete( 'NO_COLOR' )
    assert_equal "\e[34mx\e[0m", Goo::Output.new( out ).paint( 'x', :title )
    ENV[ 'NO_COLOR' ] = '1'
    assert_equal 'x', Goo::Output.new( out ).paint( 'x', :title )
  ensure
    %w[NO_COLOR TERM].each { |name| ENV[ name ] = was[ name ] } if was
  end

end
