require 'test_helper'

class BaseTest < Minitest::Test

  #
  # Get the default context for an Engine in TEST.
  #
  def default_context
    return Gloo::App::EngineContext.new(
      [ '--quiet' ], nil, nil, default_user_root )
  end

  #
  # Get the default user root for testing.
  #
  def default_user_root
    path = File.dirname( File.dirname( File.absolute_path( __FILE__ ) ) )
    # path = File.dirname( File.dirname( path ) )
    path = File.join( path, 'test', 'gloo' )
    return path
  end

  #
  # Run a block with ARGV set to the given words, as if the host
  # process had been started with them, then put ARGV back.
  #
  def with_host_argv( words )
    saved = ARGV.dup
    ARGV.replace( words )
    yield
  ensure
    ARGV.replace( saved )
  end

  #
  # Run a block with Ruby's deprecation warnings on, and fail if it
  # prints any. Eg. adding to a string literal warns "literal string
  # will be frozen in the future" on Ruby 4 (an error in a later Ruby).
  # On Ruby 3.3 there's no such warning, so this passes.
  #
  def assert_no_deprecation_warnings
    saved = Warning[ :deprecated ]
    Warning[ :deprecated ] = true
    _, err = capture_io { yield }
    assert_empty err.lines.grep( /warning:/ ), 'expected no deprecation warnings'
  ensure
    Warning[ :deprecated ] = saved
  end

end
