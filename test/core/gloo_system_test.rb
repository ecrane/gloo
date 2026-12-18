require 'test_helper'
require 'minitest/mock'

class GlooSystemTest < BaseEngineTest

  def test_the_typename
    assert_equal 'gloo', Gloo::Core::GlooSystem.typename
  end

  def test_the_short_typename
    assert_equal '$', Gloo::Core::GlooSystem.short_typename
  end

  def test_doc_data
    data = Gloo::Core::GlooSystem.doc_data
    assert_equal Gloo::Core::GlooSystem.typename, data[:name]
    assert_equal Gloo::Core::GlooSystem.short_typename, data[:shortcut]
  end

  def test_marked_as_cannot_be_created
    refute Gloo::Core::GlooSystem.can_create?
    assert Gloo::Objs::Script.can_create?
    assert Gloo::Objs::String.can_create?
  end

  def test_cannot_be_created
    assert_equal 0, @engine.heap.root.child_count
    i = @engine.parser.parse_immediate 'create s as gloo :'
    i.run
    assert_equal 0, @engine.heap.root.child_count
    i = @engine.parser.parse_immediate 'create s as $ :'
    i.run
    assert_equal 0, @engine.heap.root.child_count
  end

  def test_param
    pn = Gloo::Core::Pn.new( @engine, '$.hostname' )
    o = Gloo::Core::GlooSystem.new( @engine, pn )
    assert o
    assert o.pn
    assert_equal 'hostname', o.param

    pn = Gloo::Core::Pn.new( @engine, '$.user.home' )
    o = Gloo::Core::GlooSystem.new( @engine, pn )
    assert o
    assert o.pn
    assert_equal 'user_home', o.param
  end

  def test_no_value
    i = @engine.parser.parse_immediate 'show $.asdfjasdfj'
    i.run
    assert_equal false, @engine.heap.it.value
  end

  def test_hostname
    i = @engine.parser.parse_immediate 'show $.hostname'
    i.run
    assert_equal Socket.gethostname, @engine.heap.it.value
  end

  def test_user
    with_env( 'USER' => 'mac_user' ) do
      i = @engine.parser.parse_immediate 'show $.user'
      i.run
      i = @engine.heap.it.value
      assert_equal 'mac_user', i

      # same as this
      j = @engine.parser.parse_immediate 'show gloo.user'
      j.run
      j = @engine.heap.it.value
      assert_equal 'mac_user', j
      assert_equal i, j
    end
  end

  def test_user_from_username_when_user_is_not_set
    with_env( 'USER' => nil, 'USERNAME' => 'win_user' ) do
      assert_equal 'win_user', user_answer
    end
  end

  def test_user_from_username_when_user_is_blank
    with_env( 'USER' => ' ', 'USERNAME' => 'win_user' ) do
      assert_equal 'win_user', user_answer
    end
  end

  def test_user_from_the_system_when_neither_is_set
    with_env( 'USER' => nil, 'USERNAME' => nil ) do
      assert_equal Gloo::Core::GlooSystem.system_user, user_answer
      refute_empty user_answer.to_s
    end
  end

  def test_system_user_is_the_login_or_account_name
    assert_equal( Etc.getlogin || Etc.getpwuid.name, Gloo::Core::GlooSystem.system_user )
  end

  def test_system_user_is_nil_when_the_system_cannot_say
    Etc.stub :getlogin, -> { raise SystemCallError, 'no login' } do
      assert_nil Gloo::Core::GlooSystem.system_user
    end
  end

  def test_gloo_home
    i = @engine.parser.parse_immediate 'show $.gloo.home'
    i.run
    i = @engine.heap.it.value
    assert_equal @engine.settings.user_root, i

    # same as this
    j = @engine.parser.parse_immediate 'show gloo.gloo_home'
    j.run
    j = @engine.heap.it.value
    assert_equal @engine.settings.user_root, j
    assert_equal i, j
  end

  def test_gloo_config
    i = @engine.parser.parse_immediate 'show $.gloo.config'
    i.run
    assert_equal @engine.settings.config_path, @engine.heap.it.value
  end

  def test_gloo_project_path
    i = @engine.parser.parse_immediate 'show $.gloo.projects'
    i.run
    assert_equal @engine.settings.project_path, @engine.heap.it.value
  end

  def test_gloo_log_path
    i = @engine.parser.parse_immediate 'show $.gloo.log'
    i.run
    assert_equal @engine.settings.log_path, @engine.heap.it.value
  end

  def test_gloo_tmp_path
    i = @engine.parser.parse_immediate 'show $.gloo.tmp'
    i.run
    assert_equal @engine.settings.tmp_path, @engine.heap.it.value

    # same as this
    j = @engine.parser.parse_immediate 'show $.gloo_tmp'
    j.run
    assert_equal @engine.settings.tmp_path, @engine.heap.it.value
  end

  def test_gloo_tmp_in_doc_data
    children = Gloo::Core::GlooSystem.doc_data[ :children ]
    assert children.any? { |c| c.start_with?( 'gloo_tmp ' ) }
  end

  def test_screen_lines
    i = @engine.parser.parse_immediate 'show $.screen.lines'
    i.run
    assert_equal Gloo::App::Settings.lines( @engine ), @engine.heap.it.value

    i = @engine.parser.parse_immediate 'show $.screen_lines'
    i.run
    assert_equal Gloo::App::Settings.lines( @engine ), @engine.heap.it.value
  end

  def test_screen_cols
    i = @engine.parser.parse_immediate 'show $.screen.cols'
    i.run
    assert_equal Gloo::App::Settings.cols( @engine ), @engine.heap.it.value

    i = @engine.parser.parse_immediate 'show $.screen_cols'
    i.run
    assert_equal Gloo::App::Settings.cols( @engine ), @engine.heap.it.value
  end

  def test_line
    i = @engine.parser.parse_immediate 'show $.line'
    i.run
    assert_equal "\n", @engine.heap.it.value
  end

  def test_platform_os
    i = @engine.parser.parse_immediate 'show $.platform.os'
    i.run
    assert_equal RUBY_PLATFORM, @engine.heap.it.value
  end

  def test_os_name
    @engine.parser.run 'eval $.platform_mac?'
    is_mac = @engine.heap.it.value

    @engine.parser.run 'eval $.platform_windows?'
    is_windows = @engine.heap.it.value

    @engine.parser.run 'eval $.platform_linux?'
    is_linux = @engine.heap.it.value

    @engine.parser.run 'eval $.platform_wsl?'
    is_wsl = @engine.heap.it.value

    # Assert that only 1 of these is true
    assert (is_mac || is_windows || is_linux || is_wsl)
  end

  #
  # Run the block with the given environment variables set (nil
  # unsets one), and put them back afterwards.
  #
  def with_env( vars )
    saved = vars.keys.to_h { |k| [ k, ENV[ k ] ] }
    vars.each { |k, v| ENV[ k ] = v }
    yield
  ensure
    saved.each { |k, v| ENV[ k ] = v }
  end

  #
  # The answer to $.user.
  #
  def user_answer
    @engine.parser.run 'eval $.user'
    return @engine.heap.it.value
  end

  #
  # Ask each platform_*? message with the os gem faking the given
  # platform; return the answers keyed by platform name.
  #
  def platform_answers( linux:, mac:, windows:, posix: )
    answers = {}
    OS.stub :linux?, linux do
      OS.stub :mac?, mac do
        OS.stub :windows?, windows do
          OS.stub :posix?, posix do
            %w[linux mac windows unix].each do |name|
              @engine.parser.run "eval $.platform_#{name}?"
              answers[ name ] = @engine.heap.it.value
            end
          end
        end
      end
    end
    return answers
  end

  #
  # On Linux only platform_linux? and platform_unix? are true.
  #
  def test_platform_messages_on_linux
    a = platform_answers( linux: true, mac: false, windows: false, posix: true )
    assert_equal( { 'linux' => true, 'mac' => false, 'windows' => false, 'unix' => true }, a )
  end

  #
  # On a Mac platform_linux? is false, though a Mac is POSIX.
  #
  def test_platform_messages_on_mac
    a = platform_answers( linux: false, mac: true, windows: false, posix: true )
    assert_equal( { 'linux' => false, 'mac' => true, 'windows' => false, 'unix' => true }, a )
  end

  #
  # On Windows only platform_windows? is true.
  #
  def test_platform_messages_on_windows
    a = platform_answers( linux: false, mac: false, windows: true, posix: false )
    assert_equal( { 'linux' => false, 'mac' => false, 'windows' => true, 'unix' => false }, a )
  end

  def test_open_for_platform
    assert Gloo::Core::GlooSystem.open_for_platform
  end

end
