require_relative '../goo_test_helper'

#
# goo test and goo run, with what starts other programs replaced: every
# command is noted, and nothing is run.
#
class GooTestRunTest < GooTest

  INSTALLED = { 'gloo' => '9.8', 'gloo-test' => '1.0', 'gloo-web' => '1.0', 'gloo-db' => '1.0',
                'minitest' => '6.0', 'minitest-mock' => '5.27' }.freeze

  #
  # Notes each command, and fails those with a word that matches.
  #
  class FakeLauncher
    attr_reader :ran, :became

    # Set up with what fails.
    def initialize( fails )
      @fails = fails
      @ran = []
    end

    # Note the command. Did it go well?
    def run( env, command, dir )
      @ran << [ env, command, dir ]
      return !( @fails && command.join( ' ' ).match?( @fails ) )
    end

    # Note the command that takes over.
    def become( env, command )
      @became = [ env, command ]
    end
  end

  #
  # A developer's folder: gloo, two libraries and two extensions, all
  # with tests (one extension has only gloo tests).
  #
  def setup
    super
    @gloo = make_gloo( 'dev/gloo' )
    write_gemspec( 'dev/gloo/gloo.gemspec', '9.8' )
    write( 'dev/gloo/test/verbs/show_test.rb' )
    write( 'dev/gloo/test/verbs/put_test.rb' )
    write( 'dev/gloo/test.gloo/verbs/show.test.gloo' )
    %w[db web].each { |name| write_library( name ) }
    @web = File.join( @dir, 'dev/gloo_core_libraries/gloo-web' )
    write( 'home/gloo/extensions/beep/test/beep.test.gloo' )
    write( 'home/gloo/extensions/git/test/git_test.rb' )
    write( 'home/gloo/extensions/git/src/git.rb' )
  end

  #
  # Write a library with a test of each kind.
  #
  def write_library( name, ruby: '>= 3.2', loads: name )
    dir = "dev/gloo_core_libraries/gloo-#{name}"
    write_gemspec( "#{dir}/gloo-#{name}.gemspec", '1.0', ruby )
    write( "#{dir}/test/#{name}_test.rb" )
    write( "#{dir}/test/#{name}.test.gloo", "load lib #{loads}\n" )
  end

  #
  # Run goo with the words. Gives back the exit status, what it showed
  # and what it reported.
  #
  def run_goo( *words, from: @gloo, installed: INSTALLED, fails: nil, missing: [], env: { 'LANG' => 'en_US.UTF-8', 'USER' => 'me' } )
    out = StringIO.new
    err = StringIO.new
    gems = fake_gems( installed )
    gems.define_singleton_method( :missing ) { |_spec| missing }
    gems.define_singleton_method( :folder ) { |name| installed[ name ] && "/gems/#{name}" }
    config = Goo::Config.new( @home )
    source = Goo::Source.new( config, from: from, root: @home )
    @launcher = FakeLauncher.new( fails )
    status = Goo::Runner.new(
      out: Goo::Output.new( out, err ), config: config, source: source, gems: gems,
      tester: Goo::Tester.new( source, gems, @launcher, env: env ) ).run( words )
    return status, out.string, err.string
  end

  #
  # The files each command was given, by name.
  #
  def files
    return @launcher.ran.map { |_, command, _| command.grep( /_test\.rb\z|\.test\.gloo\z/ ).map { |f| File.basename( f ) } }
  end

  #
  # The last command's RUBYLIB, as folders.
  #
  def ruby_lib
    return @launcher.ran.last.first[ 'RUBYLIB' ].split( File::PATH_SEPARATOR )
  end

  def test_no_name_is_the_project_youre_in
    status, = run_goo( 'test' )
    assert_equal 0, status
    assert_equal [ %w[put_test.rb show_test.rb], %w[show.test.gloo] ], files
    assert_equal [ @gloo, @gloo ], @launcher.ran.map( &:last )

    run_goo( 'test', from: File.join( @web, 'test' ) )
    assert_equal [ %w[web_test.rb], %w[web.test.gloo] ], files

    write_config( "goo:\n  gloo_path: #{@gloo}\n" )
    run_goo( 'test', from: File.join( @home, 'extensions/beep' ) )
    assert_equal [ %w[beep.test.gloo] ], files
  end

  def test_no_name_outside_any_project_asks
    status, _, err = run_goo( 'test', from: File.join( @dir, 'dev' ) )
    assert_equal 1, status
    assert_includes err, 'Test what?'
    assert_empty @launcher.ran
  end

  def test_by_name_with_or_without_gloo
    [ 'web', 'gloo-web' ].each do |name|
      run_goo( 'test', name )
      assert_equal [ %w[web_test.rb], %w[web.test.gloo] ], files
    end
    run_goo( 'test', 'git', 'gloo' )
    assert_equal [ %w[git_test.rb], %w[put_test.rb show_test.rb], %w[show.test.gloo] ], files
  end

  def test_one_kind
    run_goo( 'test', '--unit' )
    assert_equal [ %w[put_test.rb show_test.rb] ], files
    run_goo( 'test', '--gloo' )
    assert_equal [ %w[show.test.gloo] ], files
  end

  def test_a_file_or_folder
    run_goo( 'test', 'test/verbs/show_test.rb' )
    assert_equal [ %w[show_test.rb] ], files
    run_goo( 'test', 'test.gloo/verbs' )
    assert_equal [ %w[show.test.gloo] ], files
    run_goo( 'test', 'verbs', from: File.join( @gloo, 'test' ) )
    assert_equal [ %w[put_test.rb show_test.rb] ], files
  end

  def test_a_slash_means_the_folder_not_the_library
    write_library( 'test' )
    run_goo( 'test', 'test', from: @web )
    assert_equal %w[test_test.rb], files.first
    run_goo( 'test', 'test/', from: @web )
    assert_equal %w[web_test.rb], files.first
  end

  def test_what_cant_be_tested
    { 'nope' => "There's nothing called nope", 'lib' => 'no tests to run for lib', @dir => "isn't in gloo" }.each do |word, message|
      status, _, err = run_goo( 'test', word )
      assert_equal 1, status
      assert_includes err, message
      assert_empty @launcher.ran
    end
    _, _, err = run_goo( 'test', 'beep', '--unit' )
    assert_includes err, 'no tests to run for beep with --unit'
    _, _, err = run_goo( 'test', '--unit', '--gem' )
    assert_includes err, 'do not go together'
  end

  def test_everything_carries_on_past_a_failure
    status, out, = run_goo( 'test', 'all', fails: /web_test/ )
    assert_equal 1, status
    assert_equal 8, @launcher.ran.size
    assert_match( /gloo-web +FAILED +ok/, out )
    assert_match( /gloo-db +ok +ok/, out )
    assert_match( /beep +- +ok/, out )
    assert_includes out, '1 failed.'
  end

  def test_only_the_libraries_or_the_extensions
    status, out, = run_goo( 'test', 'libs' )
    assert_equal 0, status
    assert_equal %w[db_test.rb db.test.gloo web_test.rb web.test.gloo], files.flatten
    assert_match( /gloo-web +ok +ok/, out )

    run_goo( 'test', 'exts' )
    assert_equal %w[beep.test.gloo git_test.rb], files.flatten
    run_goo( 'test', 'libs', '--unit' )
    assert_equal %w[db_test.rb web_test.rb], files.flatten
  end

  def test_a_group_with_nothing_in_it
    FileUtils.rm_rf( File.join( @home, 'extensions' ) )
    status, _, err = run_goo( 'test', 'exts' )
    assert_equal 1, status
    assert_includes err, 'There are no exts to test'
  end

  def test_everything_passing
    status, out, = run_goo( 'test', 'all' )
    assert_equal 0, status
    assert_includes out, 'All passed.'
  end

  def test_everything_leaves_out_what_needs_a_newer_ruby
    write_library( 'web', ruby: '>= 99' )
    status, out, = run_goo( 'test', 'all' )
    assert_equal 0, status
    assert_includes out, 'Leaving out gloo-web: it needs Ruby >= 99'
    refute_includes files.flatten, 'web_test.rb'
  end

  def test_one_with_a_missing_gem_stops_before_running
    status, _, err = run_goo( 'test', 'web', installed: INSTALLED.reject { |k, _| k == 'gloo-web' } )
    assert_equal 1, status
    assert_includes err, "Could not test gloo-web: gloo-web isn't installed."
    assert_includes err, 'show env'
    assert_empty @launcher.ran
  end

  # Without its gem, load lib would download the published one.
  def test_everything_doesnt_run_what_needs_a_missing_gem
    status, out, = run_goo( 'test', 'all', installed: INSTALLED.reject { |k, _| k == 'gloo-web' } )
    assert_equal 0, status
    assert_match( /gloo-web +ok +not run +gloo-web not installed/, out )
    refute_includes files.flatten, 'web.test.gloo'
    refute_includes out, 'All passed.'
    assert_includes out, 'Not everything was run.'
  end

  # A test can load a library that doesn't exist, to see the error.
  def test_a_library_that_doesnt_exist_isnt_missing
    write_library( 'web', loads: 'nosuch' )
    status, = run_goo( 'test', 'web' )
    assert_equal 0, status
  end

  def test_the_source_of_every_library_is_used
    run_goo( 'test', 'db', env: { 'LANG' => 'en_US.UTF-8', 'RUBYLIB' => '/mine' } )
    assert_equal '/gems/minitest-mock/lib', ruby_lib.first
    assert_equal '/mine', ruby_lib.last
    [ @gloo, @web, @web.sub( 'web', 'db' ) ].each { |dir| assert_includes ruby_lib, "#{dir}/lib" }
    assert_includes @launcher.ran.last[ 1 ], "#{@gloo}/lib/run.rb"
  end

  # A RUBYLIB that's already set could have the source in it.
  def test_the_installed_gems
    status, = run_goo( 'test', 'web', '--gem', env: { 'RUBYLIB' => '/mine' } )
    assert_equal 0, status
    assert_equal [ %w[web.test.gloo] ], files
    assert_equal [ '/gems/minitest-mock/lib' ], ruby_lib
    refute_includes @launcher.ran.last[ 1 ], "#{@gloo}/lib/run.rb"
  end

  def test_the_installed_gems_need_gloo_installed
    _, _, err = run_goo( 'test', 'web', '--gem', installed: INSTALLED.reject { |k, _| k == 'gloo' } )
    assert_includes err, "Could not test gloo-web: gloo isn't installed."
  end

  def test_the_terminals_settings_are_filled_in_only_if_needed
    run_goo( 'test', '--unit' )
    assert_equal %w[RUBYLIB], @launcher.ran.last.first.keys

    run_goo( 'test', '--unit', env: { 'LC_ALL' => 'C', 'LANG' => 'en_US.UTF-8' } )
    env = @launcher.ran.last.first
    assert_match( /UTF-8/, env[ 'LC_ALL' ] )
    refute_empty env[ 'USER' ]
  end

  # An extension's tests use gloo's test helper, and its code is loaded.
  def test_an_extensions_unit_tests
    run_goo( 'test', 'git' )
    command = @launcher.ran.last[ 1 ]
    assert_includes command, "#{@gloo}/test"
    assert_equal %w[git.rb git_test.rb], command.last( 2 ).map { |f| File.basename( f ) }
    assert_includes command.join( ' ' ), "require 'test_helper'"
  end

  def test_run_passes_everything_on
    run_goo( 'run', '--app', 'notes', '--help', 'x' )
    env, command = @launcher.became
    assert_equal [ "#{@gloo}/lib/run.rb", '--app', 'notes', '--help', 'x' ], command.drop( 1 )
    assert_includes env[ 'RUBYLIB' ], "#{@web}/lib"
  end

  def test_run_says_whats_missing
    status, _, err = run_goo( 'run', 'x.gloo', missing: %w[colorize] )
    assert_equal 1, status
    assert_includes err, 'colorize not installed'
    assert_nil @launcher.became
  end

  def test_the_launcher
    launcher = Goo::Launcher.new
    code = "exit( ENV['GOO_X'] == 'y' && Dir.pwd == #{@dir.inspect} )"
    assert launcher.run( { 'GOO_X' => 'y' }, [ Gem.ruby, '-e', code ], @dir )
    refute launcher.run( {}, [ Gem.ruby, '-e', code ], @dir )
  end

end
