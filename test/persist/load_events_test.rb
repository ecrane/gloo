require 'test_helper'
require 'tmpdir'
require 'minitest/mock'

#
# Which on_load, on_reload and on_unload scripts run, and what's in the
# files after. Each script adds its name to ran, which is made first
# and isn't in any file.
#
class LoadEventsTest < BaseEngineTest

  def setup
    super
    @dir = File.realpath( Dir.mktmpdir )
    @engine.parser.run 'create ran as string'
  end

  def teardown
    FileUtils.rm_rf( @dir )
    super
  end

  #
  # Write a file; its path.
  #
  def write( name, text )
    file = path( name )
    File.write( file, text )
    return file
  end

  #
  # The path of a file.
  #
  def path( name )
    return File.join( @dir, "#{name}.gloo" )
  end

  #
  # A file's text now.
  #
  def text( name )
    return File.read( path( name ) )
  end

  #
  # Load files, in order.
  #
  def load( *names )
    names.each { |name| @engine.persist_man.load( path( name ) ) }
  end

  #
  # Run a line of gloo.
  #
  def line( cmd )
    @engine.parser.run cmd
  end

  #
  # The text of an event's script that adds the word to ran, and then
  # does the other lines.
  #
  def script( event, word, *lines, indent: '  ' )
    body = [ "put ran '#{word} ' into ran", *lines ].map { |l| "#{indent}  #{l}\n" }.join
    return "#{indent}#{event} [script] :\n#{body}"
  end

  #
  # What has run since last asked.
  #
  def ran
    words = @engine.heap.root.find_child( 'ran' ).value.to_s.split
    line "put '' into ran"
    return words
  end

  #
  # A file with two roots, each with every event; its text.
  #
  def write_two
    both = %w[one two].map do |name|
      "#{name} [can] :\n  v [string] : #{name}\n" +
        %w[on_load on_reload on_unload].map { |e| script( e, "#{name}.#{e}" ) }.join
    end
    write( 'two', both.join )
    return text( 'two' )
  end

  #
  # Two files that share a root, the second with another root too.
  #
  def write_shared
    write( 'a', "app [can] :\n  x [string] : one\n" + script( 'on_load', 'a' ) + script( 'on_unload', 'bye' ) +
                script( 'on_reload', 'again' ) )
    write( 'b', "app [can] :\n  y [string] : two\n  sub [can] :\n" + script( 'on_load', 'b', indent: '    ' ) +
                "other [can] :\n  z [string] : zed\n" + script( 'on_load', 'other' ) )
    return %w[a b].map { |name| text( name ) }
  end

  #
  # An object's value.
  #
  def value( pn )
    return Gloo::Core::Pn.new( @engine, pn ).resolve&.value
  end


  # ---------------------------------------------------------------------
  #    Load
  # ---------------------------------------------------------------------

  def test_every_root_in_file_order
    write( 'a', "one [can] :\n  deep [can] :\n" + script( 'on_load', '1', indent: '    ' ) + script( 'on_load', '2' ) +
                "two [can] :\n" + script( 'on_load', '3' ) )
    load 'a'
    assert_equal %w[1 2 3], ran
  end

  def test_shorthand_roots
    write( 'a', "ns.p [can] :\n" + script( 'on_load', 'p' ) + "ns.q [can] :\n" + script( 'on_load', 'q' ) +
                "other.r [can] :\n" + script( 'on_load', 'r' ) )
    load 'a'
    assert_equal %w[p q r], ran
  end

  def test_a_top_level_on_load
    write( 'a', script( 'on_load', 'top', indent: '' ) + "one [can] :\n" + script( 'on_load', 'one' ) )
    load 'a'
    assert_equal %w[top one], ran
  end

  def test_only_the_scripts_this_file_declares
    write_shared
    load 'a'
    assert_equal %w[a], ran
    load 'b'
    assert_equal %w[b other], ran
  end

  # The first declaration wins, as for any object.
  def test_an_on_load_in_two_files_runs_once
    write( 'a', "app [can] :\n" + script( 'on_load', 'a' ) )
    write( 'b', "app [can] :\n" + script( 'on_load', 'b' ) )
    load 'a'
    assert_equal 1, capture_warnings { load 'b' }.count
    assert_equal %w[a], ran
  end

  def test_an_on_load_with_no_lines_gets_them_from_the_next_file
    write( 'a', "app [can] :\n  on_load [script] :\n  x [int] : 1\n" )
    write( 'b', "app [can] :\n" + script( 'on_load', 'b' ) )
    load 'a', 'b'
    assert_equal %w[b], ran
    load 'a'
    assert_empty ran
  end

  def test_loading_a_file_again_runs_its_scripts_again
    write_two
    load 'two', 'two'
    assert_equal %w[one.on_load two.on_load] * 2, ran
  end

  def test_an_error_does_not_stop_the_rest
    write( 'a', "one [can] :\n" + script( 'on_load', '1', 'show no.such.object' ) + "two [can] :\n" + script( 'on_load', '2' ) )
    assert_equal 1, capture_errors { load 'a' }.count
    assert_equal %w[1 2], ran
  end

  def test_a_script_unloaded_before_its_turn_does_not_run
    write( 'a', "one [can] :\n" + script( 'on_load', '1', 'tell two to unload' ) + "two [can] :\n" + script( 'on_load', '2' ) )
    load 'a'
    assert_equal %w[1], ran
  end

  def test_a_nested_load_finishes_first
    write( 'part', "part [can] :\n" + script( 'on_load', 'part' ) )
    write( 'a', "one [can] :\n" + script( 'on_load', 'start', 'load part', "put ran 'end ' into ran" ) )
    load 'a'
    assert_equal %w[start part end], ran
  end

  # Not after every file has loaded.
  def test_a_wildcard_load_runs_each_files_scripts_as_it_loads
    write( 'p1', "p1 [can] :\n" + script( 'on_load', '1', 'exists? instance p2', 'put it into ^.seen' ) + "  seen [bool] : true\n" )
    write( 'p2', "p2 [can] :\n" + script( 'on_load', '2' ) )
    @engine.persist_man.load( File.join( @dir, 'p*' ) )
    assert_equal %w[1 2], ran
    assert_equal false, value( 'p1.seen' )
  end


  # ---------------------------------------------------------------------
  #    Cycles
  # ---------------------------------------------------------------------

  def test_a_file_that_loads_itself
    write( 'a', "one [can] :\n" + script( 'on_load', '1', 'load a' ) + "two [can] :\n" + script( 'on_load', '2' ) )
    load 'a'
    refute @engine.error?
    assert_equal %w[1 2], ran
  end

  def test_files_that_load_each_other
    write( 'a', "a [can] :\n" + script( 'on_load', 'a', 'load b' ) )
    write( 'b', "b [can] :\n" + script( 'on_load', 'b', 'load a' ) )
    load 'a'
    refute @engine.error?
    assert_equal %w[a b], ran
  end

  def test_a_wildcard_that_includes_the_file_doing_the_loading
    write( 'p1', "p1 [can] :\n" + script( 'on_load', '1', "load #{@dir}/p*" ) )
    write( 'p2', "p2 [can] :\n" + script( 'on_load', '2' ) )
    load 'p1'
    refute @engine.error?
    assert_equal %w[1 2], ran
  end

  def test_a_second_file_that_names_the_loading_files_root
    write( 'a', "app [can] :\n" + script( 'on_load', 'a', 'load b' ) )
    write( 'b', "app [can] :\n  y [string] : two\n" )
    load 'a'
    refute @engine.error?
    assert_equal %w[a], ran
  end

  def test_once_a_load_is_over_the_file_can_be_loaded_again
    write( 'a', "a [can] :\n" + script( 'on_load', 'a', 'load a' ) )
    load 'a', 'a'
    assert_equal %w[a a], ran
  end


  # ---------------------------------------------------------------------
  #    Quit
  # ---------------------------------------------------------------------

  def test_quit_skips_the_rest
    write( 'p1', "p1 [can] :\n" + script( 'on_load', '1', 'quit' ) + "  s [can] :\n" + script( 'on_load', 's', indent: '    ' ) +
                 "more [can] :\n" + script( 'on_load', 'more' ) )
    write( 'p2', "p2 [can] :\n" + script( 'on_load', '2' ) )
    @engine.persist_man.load( File.join( @dir, 'p*' ) )
    assert_equal %w[1], ran
    assert_nil @engine.heap.root.find_child( 'p2' )
  end

  # An embedded engine goes on being used after a quit.
  def test_a_load_after_a_quit_works
    line 'quit'
    write_two
    load 'two'
    assert_equal %w[one.on_load two.on_load], ran
  end


  # ---------------------------------------------------------------------
  #    Reload
  # ---------------------------------------------------------------------

  def test_reloading_an_object_runs_its_on_load
    write_two
    load 'two'
    ran
    %w[one two].each do |name|
      line "put 'changed' into #{name}.v"
      capture_warnings { line "tell #{name} to reload" }
      assert_equal [ "#{name}.on_reload", "#{name}.on_load" ], ran
      assert_equal name, value( "#{name}.v" )
    end
  end

  def test_reloading_an_object_leaves_the_files_other_objects
    before = write_two
    load 'two'
    assert_empty( capture_warnings { line 'tell one to reload' } )
    line "put 'changed' into two.v"
    capture_warnings { line 'tell one to reload' }
    assert_equal 'changed', value( 'two.v' )
    line 'save'
    assert_equal before.sub( 'v [string] : two', 'v [string] : changed' ), text( 'two' )
  end

  def test_reloading_an_object_in_several_files
    before = write_shared
    load 'a', 'b'
    ran
    line 'tell app to reload'
    assert_equal %w[again a b], ran
    assert_equal %w[one two zed], %w[app.x app.y other.z].map { |pn| value( pn ) }
    line 'save'
    assert_equal before, [ text( 'a' ), text( 'b' ) ]
  end

  # With part of it saved to a file of its own.
  def test_reloading_an_object_with_a_part_in_another_file
    write( 'cfg', "cfg [can] :\n  x [int] : 1\n  sub [can] :\n    y [int] : 2\n" )
    load 'cfg'
    line "save cfg.sub to #{path( 'sub' )}"
    before = [ text( 'cfg' ), text( 'sub' ) ]
    line 'tell cfg to reload'
    assert_equal 2, value( 'cfg.sub.y' )
    line 'save'
    assert_equal before, [ text( 'cfg' ), text( 'sub' ) ]
  end

  def test_an_on_load_that_reloads_its_own_object
    write( 'a', "a [can] :\n" + script( 'on_load', 'load', 'tell a to reload' ) + script( 'on_reload', 'reload' ) )
    load 'a'
    refute @engine.error?
    assert_equal %w[load reload], ran
    line 'tell a to reload'
    refute @engine.error?
    assert_equal %w[reload load reload], ran
  end

  # Whether its turn has been or is still to come, it ends up set up.
  def test_an_on_load_that_reloads_another_root
    write( 'a', "one [can] :\n" + script( 'on_load', '1', 'tell two to reload' ) + "two [can] :\n" + script( 'on_load', '2' ) )
    load 'a'
    assert_equal %w[1 2], ran

    write( 'b', "p [can] :\n" + script( 'on_load', 'p' ) + "q [can] :\n" + script( 'on_load', 'q', 'tell p to reload' ) )
    load 'b'
    assert_equal %w[p q p], ran
  end

  def test_the_reload_verb_runs_each_on_reload_once
    write_shared
    write_two
    load 'a', 'b', 'two'
    ran
    ran_obj = @engine.heap.root.find_child( 'ran' )
    @engine.stub( :restart, nil ) { @engine.persist_man.reload_all }
    assert_equal %w[again one.on_reload two.on_reload], ran_obj.value.split
  end


  # ---------------------------------------------------------------------
  #    Unload
  # ---------------------------------------------------------------------

  def test_the_unload_verb_runs_each_on_unload_once
    write_shared
    write_two
    write( 'top', script( 'on_unload', 'top', indent: '' ) )
    load 'a', 'b', 'two', 'top'
    ran_obj = @engine.heap.root.find_child( 'ran' )
    ran
    line 'unload'
    assert_equal %w[bye one.on_unload two.on_unload top], ran_obj.value.split
    assert_empty @engine.persist_man.maps
  end

  def test_unloading_one_root_keeps_the_file_whole
    before = write_two
    %w[one two].permutation.each do |gone, kept|
      write_two
      load 'two'
      line "tell #{gone} to unload"
      assert_equal 1, @engine.persist_man.maps.count
      line "put 'changed' into #{kept}.v"
      warnings = capture_warnings { line 'save' }
      refute( warnings.any? { |w| w.include?( kept ) }, warnings.inspect )
      line "save #{kept}"
      assert_equal before.sub( "v [string] : #{kept}", 'v [string] : changed' ), text( 'two' )
      line "tell #{kept} to unload"
      assert_empty @engine.persist_man.maps
    end
  end

  def test_a_root_unloaded_stays_that_way_when_another_is_reloaded
    before = write_two
    load 'two'
    line 'tell one to unload'
    ran
    line 'tell two to reload'
    assert_equal %w[two.on_reload two.on_load], ran
    assert_nil @engine.heap.root.find_child( 'one' )
    line 'save'
    assert_equal before, text( 'two' )

    load 'two'
    assert_equal 'one', value( 'one.v' )
    line 'save'
    assert_equal before, text( 'two' )
  end

  # Deleting an object in a root is a change to the file, as before.
  def test_unloading_a_child_still_takes_it_out_of_the_file
    write_two
    load 'two'
    line 'tell one.v to unload'
    line 'save'
    refute_includes text( 'two' ), 'v [string] : one'
    assert_includes text( 'two' ), 'v [string] : two'
  end

end
