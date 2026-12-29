require_relative '../goo_test_helper'

class GooBuildTest < GooTest

  TOOLS = { 'rake' => '13.0', 'minitest' => '6.0', 'minitest-mock' => '5.27' }.freeze

  #
  # A developer's folder: gloo, and libraries where gloo-aaa needs
  # nothing but gloo, and gloo-sqlite needs gloo-db too.
  #
  def setup
    super
    @gloo = make_gloo( 'dev/gloo' )
    write_gemspec( 'dev/gloo/gloo.gemspec', '9.8' )
    { 'aaa' => %w[gloo], 'sqlite' => %w[gloo gloo-db], 'db' => %w[gloo], 'test' => %w[gloo] }.each do |name, needs|
      write_library( name, needs )
    end
    @ran = []
  end

  #
  # Write a library's gemspec.
  #
  def write_library( name, needs = [], ruby: '>= 3.2', files: [] )
    file = write_gemspec( "dev/libs-gloo/gloo-#{name}/gloo-#{name}.gemspec", '1.0', ruby )
    more = needs.map { |need| "  s.add_dependency '#{need}'\n" }.join + "  s.files = #{files.inspect}\n"
    text = File.read( file )
    File.write( file, text.sub( /^end\n\z/, "#{more}end\n" ) )
    write_config( "goo:\n  libs_path: #{@dir}/dev/libs-gloo\n" )
  end

  #
  # Run goo build with gem replaced: every command is noted, and fails
  # if its words match. Nothing is built or installed.
  #
  def build( *words, installed: TOOLS, fails: nil, from: @gloo )
    gems = fake_gems( installed )
    out = StringIO.new
    err = StringIO.new
    output = Goo::Output.new( out, err )
    command = lambda do |gem_words, dir|
      @ran << [ gem_words, dir ]
      line = gem_words.join( ' ' )
      fails && line.match?( fails ) ? [ false, "the log of #{line}" ] : [ true, 'all is well' ]
    end
    config = Goo::Config.new( @home )
    status = Goo::Runner.new(
      out: output, config: config, source: Goo::Source.new( config, from: from, root: @home ),
      gems: gems, builder: Goo::Builder.new( output, gems, command ) ).run( [ 'build', *words ] )
    return status, out.string, err.string
  end

  #
  # The gems built, in order.
  #
  def built
    return @ran.map( &:first ).select { |w| w.first == 'build' }.map { |w| w[ 1 ].delete_suffix( '.gemspec' ) }
  end

  def test_all_in_the_order_they_need_each_other
    status, out, err = build( 'all' )
    assert_equal 0, status
    assert_empty err
    assert_equal %w[gloo gloo-test gloo-db gloo-aaa gloo-sqlite], built
    assert_match( /gloo-db +- +1\.0$/, out )
    refute_match( /all is well/, out )
  end

  def test_by_name_short_or_full_in_the_right_order
    assert_equal 0, build( 'sqlite', 'gloo-db', 'db' ).first
    assert_equal %w[gloo-db gloo-sqlite], built
  end

  def test_required_is_what_the_core_tests_need
    %w[yaml md].each { |name| write_library( name, %w[gloo] ) }
    assert_equal 0, build( 'required' ).first
    assert_equal %w[gloo gloo-test gloo-yaml], built

    @ran.clear
    assert_equal 0, build( 'required', 'aaa', 'gloo' ).first
    assert_equal %w[gloo gloo-test gloo-aaa gloo-yaml], built
  end

  # gloo's own tests, gloo and unit, load the required libraries and no
  # others. (A made-up one, for a test of how libraries load, has 'fake'
  # or 'nosuch' in its name.)
  def test_required_matches_what_the_tests_load
    root = File.expand_path( '../../..', __dir__ )
    files = Dir.glob( [ 'test.gloo/**/*.gloo', 'test/**/*.{gloo,rb}' ], base: root ).reject { |f| f.start_with?( 'test/goo/' ) }
    text = files.map { |f| File.read( File.join( root, f ), encoding: 'UTF-8' ) }.join( "\n" )
    loaded = text.scan( /^\s*load lib (\w+)\s*$|run\(? ?'load lib (\w+)|load_lib\(? ?'(\w+)'/ ).flatten.compact.uniq
    loaded = loaded.grep_v( /fake|nosuch/ ).map { |name| "gloo-#{name}" }
    assert_equal Goo::Libraries::FOR_TESTS.sort, loaded.sort & Goo::Libraries::FOR_TESTS
    assert_empty loaded - Goo::Libraries::FOR_TESTS
  end

  def test_with_no_name_builds_the_project_you_are_in
    { '' => 'gloo', '/lib' => 'gloo' }.each do |sub, name|
      assert_equal 0, build( from: @gloo + sub ).first
      assert_equal [ name ], built
      @ran.clear
    end

    lib = File.join( @dir, 'dev/libs-gloo/gloo-aaa' )
    FileUtils.mkdir_p( File.join( lib, 'test' ) )
    [ lib, File.join( lib, 'test' ) ].each do |dir|
      assert_equal 0, build( from: dir ).first
      assert_equal %w[gloo-aaa], built
      @ran.clear
    end
  end

  def test_with_no_name_outside_a_project
    [ @dir, File.join( @dir, 'dev/libs-gloo' ) ].each do |dir|
      status, _, err = build( from: dir )
      assert_equal 1, status
      assert_match( /Build what\? This folder isn't in gloo or a library/, err )
    end
    assert_empty @ran
  end

  # goo.yml says to use another copy: don't quietly build that one.
  def test_with_no_name_in_a_copy_goo_is_not_using
    other = make_gloo( 'other/gloo' )
    write_config( "goo:\n  gloo_path: #{@gloo}\n  libs_path: #{@dir}/dev/libs-gloo\n" )
    status, _, err = build( from: other )
    assert_equal 1, status
    assert_match( %r{Could not build .*other/gloo: it isn't the source goo is using}, err )
    assert_empty @ran
  end

  def test_unknown_names_are_reported_together_and_nothing_is_built
    status, _, err = build( 'db', 'nope', 'nada' )
    assert_equal 1, status
    assert_match( /no source for gloo-nope, gloo-nada\. There is for: gloo, aaa, db, sqlite, test/, err )
    assert_empty @ran
  end

  def test_no_source
    write_config( '' )
    status, _, err = build( 'all' )
    assert_equal 1, status
    assert_match( /the source of the core libraries was not found/, err )
    assert_empty @ran
  end

  def test_a_library_this_ruby_is_too_old_for
    write_library( 'new', ruby: '>= 99' )
    status, out, = build( 'all' )
    assert_equal 0, status
    assert_match( /Leaving out gloo-new: it needs Ruby >= 99/, out )
    refute_includes built, 'gloo-new'

    @ran.clear
    status, _, err = build( 'new' )
    assert_equal 1, status
    assert_match( /gloo-new needs Ruby >= 99/, err )
    assert_empty @ran
  end

  def test_everything_wrong_is_reported_before_building
    write( 'dev/libs-gloo/gloo-aaa/gloo-aaa.gemspec', 'x do' )
    write( 'dev/libs-gloo/gloo-db/gloo-db.gemspec', 'x do' )
    status, _, err = build( 'gloo', 'aaa', 'db' )
    assert_equal 1, status
    assert_match( /gloo-aaa\.gemspec can't be read/, err )
    assert_match( /gloo-db\.gemspec can't be read/, err )
    assert_empty @ran
  end

  def test_a_failure_shows_its_log_and_stops_only_what_needs_it
    status, out, err = build( 'all', fails: /build gloo-db/ )
    assert_equal 1, status
    assert_equal "the log of build gloo-db.gemspec --output gloo-db.built.gem\n", err
    assert_equal %w[gloo gloo-test gloo-db gloo-aaa], built
    assert_match( /gloo-db +- +- +NOT BUILT: could not build it/, out )
    assert_match( /gloo-sqlite +- +- +NOT BUILT: needs gloo-db/, out )
    assert_match( /gloo-aaa +- +1\.0$/, out )
  end

  def test_a_failed_install
    status, out, = build( 'aaa', fails: /install .*aaa/ )
    assert_equal 1, status
    assert_match( /NOT BUILT: could not install it/, out )
  end

  def test_missing_tools_are_installed
    assert_equal 0, build( 'gloo', installed: { 'rake' => '13.0' } ).first
    assert_equal %w[install --no-document minitest minitest-mock], @ran.last.first

    status, _, err = build( 'gloo', installed: {}, fails: /minitest-mock/ )
    assert_equal 1, status
    assert_match( /Could not install rake, minitest, minitest-mock/, err )
  end

  def test_warns_of_a_file_the_gemspec_leaves_out
    write_library( 'aaa', files: [ 'lib/a.rb' ] )
    %w[a.rb b.rb VERSION VERSION_NOTES].each { |f| write( "dev/libs-gloo/gloo-aaa/lib/#{f}" ) }
    assert_equal "gloo-aaa's gemspec doesn't list lib/b.rb, so the gem won't have it.\n", build( 'aaa' )[ 2 ]
  end

  def test_warns_when_a_newer_one_is_installed
    status, _, err = build( 'aaa', installed: TOOLS.merge( 'gloo-aaa' => '1.1' ) )
    assert_equal 0, status
    assert_match( /gloo-aaa 1\.1 is installed, newer than the source \(1\.0\)/, err )
  end

  def test_the_scratch_copies_are_removed
    build( 'all' )
    @ran.each { |_, dir| refute File.exist?( dir ) unless dir == Dir.pwd }

    assert_raises( Interrupt ) do
      stop = ->( _, dir ) { @ran = [ dir ]; raise Interrupt }
      items = [ Goo::Libraries.new( source_from( @gloo ), fake_gems( {} ) ).gloo ]
      Goo::Builder.new( Goo::Output.new( StringIO.new ), fake_gems( {} ), stop ).build( items )
    end
    refute File.exist?( @ran.first )
  end

  # With the real gem command: the copy has no .git and the new file, and
  # nothing is written in the source.
  def test_a_real_build_from_the_scratch_copy
    write( 'dev/gloo/.git/config' )
    write( 'dev/gloo/lib/new.rb', '# new' )
    before = Dir.glob( '**/*', File::FNM_DOTMATCH, base: @gloo ).sort
    real = Goo::Builder.new( Goo::Output.new( StringIO.new ), fake_gems( {} ) )
    seen = nil
    command = lambda do |words, dir|
      next [ true, '' ] if words.first == 'install'

      seen = Dir.children( dir ).sort
      result = Goo::GemCommand.run( words, dir )
      assert File.exist?( File.join( dir, 'gloo.built.gem' ) )
      result
    end
    items = [ Goo::Libraries.new( source_from( @gloo ), fake_gems( {} ) ).gloo ]
    results = Goo::Builder.new( Goo::Output.new( StringIO.new ), fake_gems( {} ), command ).build( items )
    assert results.first.built, results.first.why
    assert_equal %w[gloo.gemspec lib test], seen
    assert_equal before, Dir.glob( '**/*', File::FNM_DOTMATCH, base: @gloo ).sort
  end

end
