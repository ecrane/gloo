require 'test_helper'
require 'tmpdir'

class CopiesTest < BaseEngineTest

  SOURCE = <<~GLOO.freeze
    # The books.
    books [can] :
      title [string] : All books
      book [can] :
        params [can] :
          path [string] :
          page [int] : 1
        # What it's called.
        title [string] : Untitled
        tags [array] :
          red
          blue
        near [alias] : ^.title
        shared [alias] : books.book.title
        neighbour [alias] : ^^.title
        nearest [alias] : ^[can].title
        seen [string] :
        look [script] :
          # A comment, so line numbers count.
          put ^.title into ^.seen
        look_up [script] :
          put ^^.title into ^.seen
        look_type [script] :
          put ^[can].title into ^.seen
        fail [script] :
          # A comment, so line numbers count.
          put no.such.thing into ^.seen
        on_load [script] :
          put 'loaded' into ^.seen
        on_quit [script] :
          put 'quit' into ^.seen
        tick [timer] :
          every [int] : 60
          on_tick [script] :
            put 'tick' into ^^.seen
  GLOO

  #
  # Load the books, with copies of the book ready to be made.
  #
  def setup
    super
    @dir = Dir.mktmpdir
    @file = File.join( @dir, 'books.gloo' )
    File.write( @file, SOURCE )
    @engine.persist_man.load @file
    @book = find( 'books.book' )
    @book.find_child( 'seen' ).set_value ''  # on_load ran
    @copies = Gloo::Core::Copies.new( @engine, @book, 'instances' )
  end

  #
  # Remove the scratch folder.
  #
  def teardown
    super
    FileUtils.remove_entry( @dir )
  end

  #
  # The object at a path.
  #
  def find( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve
  end

  #
  # Run a line of gloo.
  #
  def run_line( line )
    @engine.parser.run line
  end

  # ---------------------------------------------------------------------
  #    Making
  # ---------------------------------------------------------------------

  def test_where_a_copy_is
    a = @copies.make
    b = @copies.make
    assert_equal 'books.book.instances.1', a.pn
    assert_equal 'books.book.instances.2', b.pn
    assert_same a, find( 'books.book.instances.1' )
    assert_equal [ a, b ], @copies.all
  end

  def test_a_name_can_be_given
    assert_equal 'books.book.instances.emma', @copies.make( name: 'emma' ).pn
  end

  def test_params_are_filled_by_position
    a = @copies.make( [ 'emma.md', '12', 'left over' ] )
    assert_equal [ 'emma.md', 12 ], a.find_child( 'params' ).children.map( &:value )
    assert_equal [ '', 1 ], @book.find_child( 'params' ).children.map( &:value )
  end

  def test_a_definition_without_params
    copies = Gloo::Core::Copies.new( @engine, find( 'books.title' ), 'instances' )
    assert_equal 'All books', copies.make( [ 'x' ] ).value
    assert_nil copies.find( [ 'x' ] )
  end

  def test_what_is_copied
    a = @copies.make
    kept = ->( o ) { [ o.class, o.name, o.value, o.doc, o.children.map( &kept_children ) ] }
    assert_equal @book.children.reject( &:holds_copies? ).map( &kept ), a.children.map( &kept )
  end

  #
  # A child's type, name and value.
  #
  def kept_children
    return ->( o ) { [ o.class, o.name, o.value ] }
  end

  def test_copies_keep_their_own_data
    a = @copies.make
    b = @copies.make
    run_line "put 'Emma' into books.book.instances.1.title"
    a.find_child( 'title' ).value << '!'
    a.find_child( 'look' ).add_line( 'show 1' )
    run_line "tell books.book.instances.1.tags to add 'green'"

    assert_equal 'Emma!', a.find_child( 'title' ).value
    [ b, @book ].each do |other|
      assert_equal 'Untitled', other.find_child( 'title' ).value
      assert_equal 1, other.find_child( 'look' ).line_count
      assert_equal 2, other.find_child( 'tags' ).child_count
    end
    assert_equal %w[0 1 2], a.find_child( 'tags' ).children.map( &:name )
  end

  def test_a_value_changed_in_place_is_not_shared
    a = @copies.make
    a.find_child( 'title' ).value << '!'
    assert_equal 'Untitled', @book.find_child( 'title' ).value
  end

  def test_a_copy_is_of_the_definition_as_it_is_now
    run_line "put 'Changed' into books.book.title"
    assert_equal 'Changed', @copies.make.find_child( 'title' ).value
  end

  def test_copies_are_not_copied
    @copies.make
    assert_nil @copies.make.find_child( 'instances' )
  end

  def test_making_runs_and_announces_nothing
    changed = []
    @engine.define_singleton_method( :value_changed ) { |o| changed << o unless quiet_sync? }
    a = @copies.make( [ 'emma.md' ] )
    assert_equal '', a.find_child( 'seen' ).value
    assert_equal [], changed
  end

  def test_a_timer_starts_stopped
    run_line 'tell books.book.tick to start'
    assert @book.find_child( 'tick' ).running?
    refute @copies.make.find_child( 'tick' ).running?
  end

  def test_a_taken_name_is_reported
    @engine.parser.run "create books.book.instances as string : 'mine'"
    errors = capture_errors { assert_nil @copies.make }
    assert_equal 1, errors.size
    assert_match( /Could not copy books\.book: it already has a child named 'instances'/, errors.first )
    assert_equal 'mine', find( 'books.book.instances' ).value
  end

  # Every type that can be created: a copy is of the same type, with the
  # same children, and none raises.
  def test_every_type_can_be_copied
    types = @dic.get_obj_types.select { |t| t.respond_to?( :can_create? ) && t.can_create? }
    assert_operator types.size, :>, 20
    types.each do |type|
      obj = @engine.factory.create( { :name => "o_#{type.typename}", :type => type.typename } )
      next unless obj

      copy = obj.copy
      assert_instance_of obj.class, copy
      assert_equal obj.name, copy.name
      assert_equal obj.children.map( &:name ), copy.children.map( &:name ), type.typename
      assert copy.children.all? { |c| c.parent.equal?( copy ) }, type.typename
    end
  end

  # ---------------------------------------------------------------------
  #    Paths
  # ---------------------------------------------------------------------

  def test_paths_in_a_copys_scripts
    a = @copies.make
    seen = a.find_child( 'seen' )
    a.find_child( 'title' ).set_value 'Emma'

    run_line 'run books.book.instances.1.look'
    assert_equal 'Emma', seen.value
    run_line 'run books.book.instances.1.look_up'
    assert_equal 'All books', seen.value
    run_line 'run books.book.instances.1.look_type'
    assert_equal 'Emma', seen.value
    assert_equal '', @book.find_child( 'seen' ).value
  end

  def test_paths_in_a_copys_aliases
    a = @copies.make
    a.find_child( 'title' ).set_value 'Emma'
    to = ->( name ) { Gloo::Objs::Alias.resolve_alias( @engine, a.find_child( name ) ) }

    assert_same a.find_child( 'title' ), to.call( 'near' )
    assert_same a.find_child( 'title' ), to.call( 'nearest' )
    assert_same find( 'books.title' ), to.call( 'neighbour' )
    assert_same @book.find_child( 'title' ), to.call( 'shared' )
  end

  def test_up_from_a_copy_in_a_copy
    a = @copies.make
    inner = Gloo::Core::Copies.new( @engine, a, 'frames' ).make
    assert_equal 'books.book.instances.1.frames.1', inner.pn
    assert_same find( 'books' ), inner.up
  end

  def test_an_error_in_a_copy_names_it
    @copies.make
    errors = capture_errors { run_line 'run books.book.instances.1.fail' }
    assert_equal 1, errors.size
    assert_match( /books\.book\.instances\.1\.fail, line 2/, errors.first )
  end

  # ---------------------------------------------------------------------
  #    Finding
  # ---------------------------------------------------------------------

  def test_find_by_params
    a = @copies.make( [ 'emma.md' ] )
    b = @copies.make( [ 'emma.md', 2 ] )
    assert_same a, @copies.find( [ 'emma.md' ] )
    assert_same b, @copies.find( [ 'emma.md', '2' ] )
    assert_nil @copies.find( [ 'persuasion.md' ] )
  end

  def test_find_uses_the_values_now
    a = @copies.make( [ 'emma.md' ] )
    a.find_child( 'params' ).find_child( 'path' ).set_value 'moved.md'
    assert_nil @copies.find( [ 'emma.md' ] )
    assert_same a, @copies.find( [ 'moved.md' ] )
  end

  def test_all_blank_never_matches
    @book.find_child( 'params' ).remove_child( @book.find_child( 'params' ).find_child( 'page' ) )
    @copies.make
    assert_nil @copies.find( [] )
    assert_nil @copies.find( [ '' ] )
  end

  # ---------------------------------------------------------------------
  #    Removing
  # ---------------------------------------------------------------------

  def test_the_container_goes_with_the_last_copy
    a = @copies.make
    b = @copies.make
    @copies.remove( a )
    assert_equal [ b ], @copies.all
    @copies.remove( b )
    assert_equal [], @copies.all
    assert_nil @book.find_child( 'instances' )
  end

  def test_numbers_are_not_used_again
    @copies.remove( @copies.make )
    assert_equal '2', @copies.make.name
    again = Gloo::Core::Copies.new( @engine, @book, 'instances' )
    assert_equal '3', again.make.name
  end

  def test_a_removed_copys_timer_stops
    a = @copies.make
    run_line 'tell books.book.instances.1.tick to start'
    tick = a.find_child( 'tick' )
    assert tick.running?
    @copies.remove( a )
    refute tick.running?
  end

  def test_removing_waits_for_a_running_script
    a = @copies.make( [ 'emma.md' ] )
    copies = @copies
    during = nil
    book = @book
    a.find_child( 'title' ).define_singleton_method( :msg_close ) do
      copies.remove( a )
      copies.remove( a )
      during = [ copies.all, copies.find( [ 'emma.md' ] ), book.find_child( 'instances' ) ]
    end
    a.find_child( 'title' ).define_singleton_method( :can_receive_message? ) { |_msg| true }
    script = a.find_child( 'look' )
    script.set_array_value( [ 'tell ^.title to close', "put 'after' into ^.seen" ] )
    run_line 'run books.book.instances.1.look'

    assert_equal [ [], nil ], during.first( 2 )
    refute_nil during.last
    assert_equal 'after', a.find_child( 'seen' ).value
    assert_nil @book.find_child( 'instances' )
  end

  def test_unloading_a_copy_takes_the_empty_container
    @copies.make
    run_line 'tell books.book.instances.1 to unload'
    assert_nil @book.find_child( 'instances' )
  end

  def test_unloading_the_definition_lets_go_of_its_copies
    a = @copies.make
    run_line 'tell books.book.instances.1.tick to start'
    run_line 'tell books to unload'
    refute a.find_child( 'tick' ).running?
    @copies.remove( a )
    assert_nil find( 'books' )
  end

  def test_reloading_starts_without_copies_but_not_the_numbers
    @copies.make
    warnings = capture_warnings { run_line 'tell books to reload' }
    assert_equal [], warnings
    assert_nil find( 'books.book.instances' )
    copies = Gloo::Core::Copies.new( @engine, find( 'books.book' ), 'instances' )
    assert_equal '2', copies.make.name
  end

  # ---------------------------------------------------------------------
  #    Saving, and what walks the heap
  # ---------------------------------------------------------------------

  def test_saving_leaves_copies_out
    a = @copies.make( [ 'emma.md' ] )
    a.find_child( 'title' ).set_value 'Emma'
    run_line 'save books'
    assert_equal SOURCE, File.read( @file )
    run_line 'tell books.book.instances.1 to save'
    assert_equal SOURCE, File.read( @file )
    run_line 'save'
    assert_equal SOURCE, File.read( @file )
  end

  def test_saving_a_definition_made_at_runtime_leaves_copies_out
    run_line 'create made as can'
    run_line "create made.x as string : 'one'"
    Gloo::Core::Copies.new( @engine, find( 'made' ), 'instances' ).make
    path = File.join( @dir, 'made.gloo' )
    run_line "save made to #{path}"
    assert_match( /x \[string\] : one/, File.read( path ) )
    refute_match( /instances/, File.read( path ) )
  end

  def test_the_file_a_copy_came_from
    assert_equal @file, @engine.persist_man.source_file_of( @copies.make ).to_s
  end

  def test_events_run_the_definitions_scripts_only
    a = @copies.make
    @engine.event_manager.on_quit
    assert_equal 'quit', @book.find_child( 'seen' ).value
    assert_equal '', a.find_child( 'seen' ).value
  end

  def test_data_leaves_copies_out
    run_line 'create made as can'
    run_line "create made.x as string : 'one'"
    Gloo::Core::Copies.new( @engine, find( 'made' ), 'instances' ).make
    data = Gloo::Convert::DataTree.new( @engine ).data_of( find( 'made' ) )
    assert_equal( { 'x' => 'one' }, data )
  end

end
