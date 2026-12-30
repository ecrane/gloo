require 'test_helper'
require 'tmpdir'

#
# Load, change, save: each scenario checks that only the expected lines
# change, and that loading the saved files into a fresh engine gives the
# same objects as the live ones. Scripts run as usual.
#
class SaveScenariosTest < BaseEngineTest

  def setup
    super
    @dir = Dir.mktmpdir
    @engine.settings.override_project_path( "#{@dir}/" )
  end

  def teardown
    FileUtils.remove_entry @dir
    super
  end

  # ---------------------------------------------------------------------
  #    A file loaded more than once
  # ---------------------------------------------------------------------

  def test_changes_are_saved_after_loading_a_file_twice
    2.times { load_file 'two', "two [can] :\n  x [int] : 1\n" }
    @engine.parser.run 'put 5 into two.x'
    @engine.parser.run 'create two.y as int : 7'
    @engine.parser.run 'save'
    assert_equal "two [can] :\n  x [int] : 5\n  y [int] : 7\n", read( 'two' )
  end

  def test_a_change_made_between_two_loads_is_saved
    load_file 'two', "two [can] :\n  x [int] : 1\n"
    @engine.parser.run 'put 5 into two.x'
    @engine.persist_man.load( path( 'two' ) )
    @engine.parser.run 'save two'
    assert_equal "two [can] :\n  x [int] : 5\n", read( 'two' )
  end

  RICH = <<~GLOO.freeze
    # top
    rich [can] :
      s [script] :
        # first
        put 1 into rich.n

        put 2 into rich.n
      inline [script] : show 'hi'
      t [text] : BEGIN
    line 1
    line 2
    END
      n [int] : 0
      d [decimal] : 1.50
      blank [string] :
      list [array] :
        red
        blue
        [can] :
          name [string] : green
  GLOO

  def test_loading_a_file_again_changes_nothing
    warnings = capture_warnings { 3.times { load_file 'rich', RICH } }
    assert_empty warnings
    rich = @engine.heap.root.find_child( 'rich' )
    assert_equal 2, rich.find_child( 's' ).value.size
    assert_equal 3, rich.find_child( 'list' ).child_count
    @engine.parser.run 'save'
    assert_equal RICH, read( 'rich' )
  end

  def test_changes_to_everything_are_saved_after_loading_again
    load_file 'rich', RICH
    @engine.parser.run "put 'full' into rich.blank"
    @engine.parser.run "put 'teal' into rich.list.0"
    @engine.parser.run "put 'lime' into rich.list.2.name"
    capture_warnings { @engine.persist_man.load( path( 'rich' ) ) }
    @engine.parser.run 'put 2.5 into rich.d'
    @engine.parser.run 'save'
    expected = RICH.sub( 'blank [string] :', 'blank [string] : full' )
                   .sub( 'red', 'teal' ).sub( 'green', 'lime' ).sub( '1.50', '2.5' )
    assert_equal expected, read( 'rich' )
    load_file 'rich', expected
    @engine.parser.run 'save'
    assert_equal expected, read( 'rich' )
  end

  def test_a_script_in_two_files_keeps_the_first_ones_lines
    a = "w [can] :\n  s [script] :\n    show 1\n    show 2\n  l [array] :\n    red\n"
    b = "w [can] :\n  s [script] :\n    show 3\n  l [array] :\n    blue\n"
    load_file 'a', a
    warnings = capture_warnings { load_file 'b', b }
    assert_equal 1, warnings.size
    assert_includes warnings.first,
                    "b.gloo:2: 's' is already declared in another loaded file with different lines " \
                    '(the first ones kept, these ignored).'
    w = @engine.heap.root.find_child( 'w' )
    assert_equal [ 'show 1', 'show 2' ], w.find_child( 's' ).value
    assert_equal %w[red blue], w.find_child( 'l' ).children.map( &:value )

    # Each file still has its own.
    @engine.parser.run 'save'
    assert_equal [ a, b ], [ read( 'a' ), read( 'b' ) ]
  end

  def test_the_same_lines_in_two_files_are_not_a_warning
    text = "w [can] :\n  s [script] :\n    # one\n    show 1\n"
    load_file 'a', text
    assert_empty( capture_warnings { load_file 'b', text.sub( 'one', 'two' ) } )
    assert_equal [ 'show 1' ], @engine.heap.root.find_child( 'w' ).find_child( 's' ).value
  end

  def test_a_script_declared_twice_in_a_file_keeps_the_first_ones_lines
    warnings = capture_warnings { load_file 'a', "s [script] :\n  show 1\ns [script] :\n  show 2\n" }
    assert_equal 1, warnings.size
    assert_includes warnings.first, "a.gloo:3: 's' is already declared above with different lines"
    assert_equal [ 'show 1' ], @engine.heap.root.find_child( 's' ).value
  end

  def test_a_script_declared_empty_gets_its_lines_from_the_next_file
    load_file 'a', "w [can] :\n  s [script] :\n"
    assert_empty( capture_warnings { load_file 'b', "w [can] :\n  s [script] :\n    show 1\n" } )
    assert_equal [ 'show 1' ], @engine.heap.root.find_child( 'w' ).find_child( 's' ).value
  end

  def test_an_item_removed_before_loading_again_stays_removed
    load_file 'a', "a [array] :\n  red\n  blue\n"
    @engine.parser.run 'tell a.0 to unload'
    @engine.persist_man.load( path( 'a' ) )
    assert_equal [ 'blue' ], @engine.heap.root.find_child( 'a' ).children.map( &:value )
    @engine.parser.run 'save'
    assert_equal "a [array] :\n  blue\n", read( 'a' )
  end

  def test_loading_an_edited_file_again_adds_what_is_new_and_keeps_the_rest
    load_file 'e', "e [can] :\n  x [int] : 1\n  s [script] :\n    show 1\n  l [array] :\n    red\n"
    edited = "e [can] :\n  x [int] : 9\n  y [int] : 2\n  s [script] :\n    show 9\n  l [array] :\n    red\n    blue\n"
    warnings = capture_warnings { load_file 'e', edited }
    assert_equal 2, warnings.size
    assert_includes warnings.first, "'x' is already loaded with a different value (1 kept, \"9\" ignored)."
    assert_includes warnings.last, "e.gloo:4: 's' is already loaded with different lines"

    e = @engine.heap.root.find_child( 'e' )
    assert_equal [ 1, 2 ], %w[x y].map { |n| e.find_child( n ).value }
    assert_equal [ 'show 1' ], e.find_child( 's' ).value.map( &:strip )
    assert_equal %w[red blue], e.find_child( 'l' ).children.map( &:value )
    @engine.parser.run 'save'
    # What's new comes last, in the order it was added.
    expected = edited.sub( ': 9', ': 1' ).sub( 'show 9', 'show 1' ).sub( "  y [int] : 2\n", '' )
    assert_equal "#{expected}  y [int] : 2\n", read( 'e' )
  end

  def test_an_object_unloaded_from_a_loaded_file_comes_back
    load_file 'two', "two [can] :\n  l [array] :\n    red\n  s [script] :\n    show 1\n"
    @engine.parser.run 'tell two.l to unload'
    @engine.parser.run 'tell two.s to unload'
    @engine.persist_man.load( path( 'two' ) )
    two = @engine.heap.root.find_child( 'two' )
    assert_equal [ 'red' ], two.find_child( 'l' ).children.map( &:value )
    assert_equal 1, two.find_child( 's' ).value.size
  end

  def test_loading_an_extracted_file_again_keeps_both_files
    load_file 'cfg', "cfg [can] :\n  name [string] : main\n  sub [can] :\n    x [int] : 1\n"
    @engine.parser.run "save cfg.sub to #{path( 'sub' )}"
    @engine.persist_man.load( path( 'cfg' ) )
    @engine.persist_man.load( path( 'sub' ) )
    assert_equal 2, @engine.persist_man.maps.count
    @engine.parser.run 'put 5 into cfg.sub.x'
    @engine.parser.run 'save'
    assert_equal "cfg [can] :\n  name [string] : main\n", read( 'cfg' )
    assert_equal "cfg.sub [can] :\n  x [int] : 5\n", read( 'sub' )
  end

  # ---------------------------------------------------------------------
  #    Helpers
  # ---------------------------------------------------------------------

  #
  # Write a file into the scratch folder and load it.
  #
  def load_file( name, text )
    File.binwrite( path( name ), text )
    @engine.persist_man.load( path( name ) )
  end

  #
  # The full path of a scratch file.
  #
  def path( name )
    return File.join( @dir, "#{name}.gloo" )
  end

  #
  # A scratch file's contents.
  #
  def read( name )
    return File.binread( path( name ) ).force_encoding( Encoding::UTF_8 )
  end

  #
  # Run gloo commands.
  #
  def gloo( *cmds )
    cmds.each { |cmd| @engine.parser.run cmd }
  end

  #
  # Load the given files into a fresh engine and check that each named
  # root has the same objects (names, types and values) as the live one.
  #
  def assert_reloads_the_same( files, roots )
    fresh = Gloo::App::Engine.new( default_context )
    fresh.log.quiet = true
    fresh.start
    files.each { |f| fresh.persist_man.load( path( f ) ) }
    roots.each do |name|
      assert_equal tree( @engine.heap.root.find_child( name ) ),
                   tree( fresh.heap.root.find_child( name ) ), "#{name} reloads differently"
    end
  end

  #
  # An object and everything under it as nested arrays.
  #
  def tree( obj )
    return nil unless obj

    # A container's value is nil when created, '' when loaded.
    value = obj.value.nil? ? '' : obj.value
    return [ obj.name, obj.type_display, value, obj.children.map { |c| tree( c ) } ]
  end

  # ---------------------------------------------------------------------
  #    Changes to values
  # ---------------------------------------------------------------------

  def test_an_edit_changes_only_that_line
    load_file 'a', "# app\napp [can] :\n  # the name\n  name [string] : old  \n  n [int] : 1\n"
    gloo "put 'new' into app.name"
    gloo 'save app'
    assert_equal "# app\napp [can] :\n  # the name\n  name [string] : new\n  n [int] : 1\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_a_message_that_changes_a_value_changes_only_that_line
    load_file 'a', "app [can] :\n  n [int] : 1\n  m [int] : 7\n"
    gloo 'tell app.n to inc'
    gloo 'save app'
    assert_equal "app [can] :\n  n [int] : 2\n  m [int] : 7\n", read( 'a' )
  end

  def test_a_value_changed_and_changed_back_is_untouched
    text = "app [can] :\n  n [int] :    1\n"
    load_file 'a', text
    gloo 'put 5 into app.n', 'put 1 into app.n'
    gloo 'save app'
    assert_equal text, read( 'a' )
  end

  def test_changes_outside_the_file_leave_it_untouched
    text = "app [can] :\n  n [int] : 1\n  s [script] :\n    put 1 into app.n\n\n    # done\n"
    load_file 'a', text
    gloo 'create other as can', 'create other.z as int : 4', 'put 9 into other.z'
    gloo 'tell app.s to run'
    gloo 'save app'
    assert_equal text, read( 'a' )
  end

  def test_a_changed_untyped_declaration_stays_untyped
    load_file 'a', "app [can] :\n  plain : old value\n"
    gloo "put 'new value' into app.plain"
    gloo 'save app'
    assert_equal "app [can] :\n  plain : new value\n", read( 'a' )
  end

  def test_a_changed_script_body_keeps_its_indentation_and_trailing_blank_lines
    load_file 'a', "app [can] :\n  s [script] :\n      show 1\n      # a note\n\n  after [int] : 1\n"
    gloo "put 'show 2' into app.s"
    gloo 'save app'
    assert_equal "app [can] :\n  s [script] :\n      show 2\n\n  after [int] : 1\n", read( 'a' )
  end

  # ---------------------------------------------------------------------
  #    Values that need a block, or can't be written exactly
  # ---------------------------------------------------------------------

  def test_appending_to_a_text_value_does_not_indent_it
    load_file 'a', "notes [can] :\n  log [text] : BEGIN\nStarted.\nEND\n  entry [text] : BEGIN\nSaved.\nEND\n"
    2.times do
      gloo 'put notes.log + notes.entry into notes.log'
      gloo 'save notes'
    end
    assert_equal "notes [can] :\n  log [text] : BEGIN\nStarted.\nSaved.\nSaved.\n  END\n" \
                 "  entry [text] : BEGIN\nSaved.\nEND\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'notes' ]
  end

  def test_a_value_ending_in_a_backslash_is_written_as_a_block
    load_file 'a', "app [can] :\n  p [string] : x\n  q [string] : y\n"
    @engine.heap.root.find_child( 'app' ).find_child( 'p' ).set_value( 'C:\\dir\\' )
    gloo 'save app'
    assert_equal "app [can] :\n  p [string] : BEGIN\nC:\\dir\\\n  END\n  q [string] : y\n", read( 'a' )
  end

  def test_a_value_ending_in_begin_is_written_as_a_block
    load_file 'a', "app [can] :\n  p [string] : x\n"
    gloo "put 'press BEGIN' into app.p"
    gloo 'save app'
    assert_includes read( 'a' ), "  p [string] : BEGIN\npress BEGIN\n  END\n"
  end

  def test_a_block_value_with_no_final_newline_warns
    load_file 'a', "app [can] :\n  t [text] : BEGIN\nStarted.\nEND\n"
    warnings = capture_warnings { gloo "put app.t + 'Done.' into app.t", 'save app' }
    assert_equal "app [can] :\n  t [text] : BEGIN\nStarted.\nDone.\n  END\n", read( 'a' )
    assert warnings.any? { |w| w.include?( "Could not save 'app.t' exactly: a block value always ends with a newline." ) }
  end

  # ---------------------------------------------------------------------
  #    Arrays
  # ---------------------------------------------------------------------

  def test_an_edited_item_changes_only_its_line
    load_file 'a', "app [can] :\n  c [array] :\n    red\n    [int] : 3\n    \"[x] done\"\n"
    gloo "put 'dark red' into app.c.0", 'put 4 into app.c.1', "put 'ok' into app.c.2"
    gloo 'save app'
    assert_equal "app [can] :\n  c [array] :\n    dark red\n    [int] : 4\n    ok\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_an_item_is_quoted_when_it_would_not_read_back
    load_file 'a', "app [can] :\n  c [array] :\n    a\n    b\n    c\n    d\n    e\n    f\n"
    gloo "put '[x] done' into app.c.0", "put '# hash' into app.c.1", "put ': colon' into app.c.2",
         "put ' spaced' into app.c.3", "put '' into app.c.4", "put '[[link]]' into app.c.5"
    gloo 'save app'
    assert_equal "app [can] :\n  c [array] :\n    \"[x] done\"\n    \"# hash\"\n    \": colon\"\n" \
                 "    \" spaced\"\n    \"\"\n    [[link]]\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_new_items_are_written_without_names
    load_file 'a', "app [can] :\n  c [array] :\n    red\n"
    gloo 'create app.c.x : blue', 'create app.c.y as int : 3', 'create app.c.z as can',
         'create app.c.3.name as string : Ann', "create app.c.w : [x] done"
    gloo 'save app'
    # The file doesn't spell int, so it's written with its own name.
    assert_equal "app [can] :\n  c [array] :\n    red\n    blue\n    [integer] : 3\n    [can] :\n" \
                 "      name [string] : Ann\n    \"[x] done\"\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_a_new_array_is_written_with_its_items
    load_file 'a', "app [can] :\n  n [int] : 1\n"
    gloo 'create app.c as array', 'create app.c.x : red', 'create app.c.y : two words'
    gloo 'save app'
    assert_equal "app [can] :\n  n [int] : 1\n  c [array] :\n    red\n    two words\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_an_item_with_a_line_break_is_a_block
    load_file 'a', "app [can] :\n  c [array] :\n    red\n"
    gloo "put 'red' into app.c.0"
    @engine.heap.root.find_child( 'app' ).find_child( 'c' ).children.first.set_value( "two\nlines\n" )
    gloo 'save app'
    assert_equal "app [can] :\n  c [array] :\n    [untyped] : BEGIN\ntwo\nlines\n    END\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_a_sorted_array_saves_in_its_new_order_with_its_comments
    load_file 'a', "app [can] :\n  c [array] :\n    pear\n    # about apple\n    apple\n    fig\n    # the end\n"
    gloo 'tell app.c to sort'
    gloo 'save app'
    assert_equal "app [can] :\n  c [array] :\n    # about apple\n    apple\n    fig\n    pear\n    # the end\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_reverse_unique_and_insert_at_save_in_order
    load_file 'a', "app [can] :\n  c [array] :\n    a\n    b\n    a\n"
    gloo 'tell app.c to unique', 'tell app.c to reverse', "tell app.c to insert_at 1 'mid'"
    gloo 'save app'
    assert_equal "app [can] :\n  c [array] :\n    b\n    mid\n    a\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_a_sorted_container_saves_in_its_new_order
    load_file 'a', "app [can] :\n  p [can] :\n    b : 2\n    a : 1\n"
    gloo 'tell app.p to sort'
    gloo 'save app'
    assert_equal "app [can] :\n  p [can] :\n    a : 1\n    b : 2\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_an_unsorted_save_keeps_the_file_as_it_was
    text = "app [can] :\n  c [array] :\n    # one\n    b\n\n    a\n"
    load_file 'a', text
    gloo "put 'b' into app.c.0"
    gloo 'save app'
    assert_equal text, read( 'a' )
  end

  def test_deleted_items_drop_their_lines
    load_file 'a', "app [can] :\n  c [array] :\n    red\n    # about green\n    green\n  n [int] : 1\n"
    gloo 'tell app.c to delete_children'
    gloo 'save app'
    assert_equal "app [can] :\n  c [array] :\n  n [int] : 1\n", read( 'a' )
  end


  # ---------------------------------------------------------------------
  #    New and deleted objects
  # ---------------------------------------------------------------------

  def test_a_new_child_follows_the_files_style
    load_file 'a', "app [can] :\n  n [int] : 1\n  box [can] :\n    x [int] : 2\n"
    gloo 'create app.k as integer : 5', 'create app.box.y as container'
    gloo 'save app'
    assert_equal "app [can] :\n  n [int] : 1\n  box [can] :\n    x [int] : 2\n    y [can] :\n  k [int] : 5\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_a_new_child_in_a_tab_file_uses_tabs
    load_file 'a', "app [container] :\n\tn [integer] : 1\n"
    gloo 'create app.k as int : 5'
    gloo 'save app'
    assert_equal "app [container] :\n\tn [integer] : 1\n\tk [integer] : 5\n", read( 'a' )
  end

  def test_deleting_an_object_drops_its_lines_and_doc
    load_file 'a', "app [can] :\n  # about x\n  x [can] :\n    y [int] : 1\n  z [int] : 2\n"
    gloo 'tell app.x to unload'
    gloo 'save app'
    assert_equal "app [can] :\n  z [int] : 2\n", read( 'a' )
  end

  def test_a_recreated_object_is_a_new_object
    load_file 'a', "app [can] :\n  # about x\n  x [string] : old\n  z [int] : 2\n"
    gloo 'tell app.x to unload', "create app.x as string : new"
    gloo 'save app'
    assert_equal "app [can] :\n  z [int] : 2\n  x [string] : new\n", read( 'a' )
  end

  def test_a_file_with_no_final_newline_keeps_it_that_way
    load_file 'a', "app [can] :\n  n [int] : 1"
    gloo 'create app.k as int : 5'
    gloo 'save app'
    assert_equal "app [can] :\n  n [int] : 1\n  k [int] : 5", read( 'a' )
  end

  def test_a_new_child_of_a_shorthand_container_is_a_shorthand_line
    load_file 'a', "page.core.users [can] :\n  n [int] : 1\n# end\n"
    gloo "create page.core.x as string : v"
    gloo 'save page'
    assert_equal "page.core.users [can] :\n  n [int] : 1\npage.core.x [string] : v\n# end\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'page' ]
  end

  def test_a_shorthand_child_of_a_declared_container_is_written_once
    text = "a [can] :\n  x [int] : 1\n\na.b [can] :\n  y [int] : 2\n"
    load_file 'a', text
    gloo 'save a'
    assert_equal text, read( 'a' )
    gloo 'put 3 into a.b.y', 'save a'
    assert_equal text.sub( 'y [int] : 2', 'y [int] : 3' ), read( 'a' )
  end

  # ---------------------------------------------------------------------
  #    One object, several declarations
  # ---------------------------------------------------------------------

  def test_an_edit_changes_only_the_first_of_same_name_lines
    load_file 'a', "naming [can] :\n  a [string] : First A\n  a [string] : Second A\n  A [string] : Capital\n"
    gloo "put 'Changed' into naming.a"
    gloo 'save naming'
    assert_equal "naming [can] :\n  a [string] : Changed\n  a [string] : Second A\n  A [string] : Capital\n", read( 'a' )
  end

  def test_deleting_an_object_declared_twice_drops_both_lines
    load_file 'a', "naming [can] :\n  a [string] : First A\n  b [int] : 1\n  a [string] : Second A\n"
    gloo 'tell naming.a to unload'
    gloo 'save naming'
    assert_equal "naming [can] :\n  b [int] : 1\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'naming' ]
  end

  def test_an_edit_in_a_namespace_changes_only_the_file_that_declares_it
    load_file 'a', "app [can] :\n  x [string] : a-x\n  shared [string] : first\n"
    load_file 'b', "app [can] :\n  y [string] : b-y\n  shared [string] : second\n"
    gloo "put 'A-X' into app.x", "put 'S' into app.shared"
    gloo 'save'
    assert_equal "app [can] :\n  x [string] : A-X\n  shared [string] : S\n", read( 'a' )
    assert_equal "app [can] :\n  y [string] : b-y\n  shared [string] : second\n", read( 'b' )
  end

  def test_a_new_child_of_a_namespace_goes_in_the_first_file
    load_file 'a', "app [can] :\n  x [string] : a-x\n"
    load_file 'b', "app [can] :\n  y [string] : b-y\n"
    gloo "create app.fresh as string : new"
    gloo 'save'
    assert_equal "app [can] :\n  x [string] : a-x\n  fresh [string] : new\n", read( 'a' )
    assert_equal "app [can] :\n  y [string] : b-y\n", read( 'b' )
  end

  # ---------------------------------------------------------------------
  #    Moves
  # ---------------------------------------------------------------------

  def test_a_move_in_one_file_carries_the_declaration_and_doc
    load_file 'a', "app [can] :\n  from [can] :\n    # the thing\n    thing [can] :\n      v [int] : 1\n  to [can] :\n    other [int] : 2\n"
    gloo 'move app.from.thing to app.to'
    gloo 'save app'
    assert_equal "app [can] :\n  from [can] :\n  to [can] :\n    other [int] : 2\n    # the thing\n    thing [can] :\n      v [int] : 1\n", read( 'a' )
    assert_reloads_the_same [ 'a' ], [ 'app' ]
  end

  def test_a_move_between_files_saves_both
    load_file 'a', "one [can] :\n  thing [string] : t\n  keep [int] : 1\n"
    load_file 'b', "two [can] :\n  other [int] : 2\n"
    gloo 'move one.thing to two'
    gloo 'save one'
    assert_equal "one [can] :\n  keep [int] : 1\n", read( 'a' )
    assert_equal "two [can] :\n  other [int] : 2\n  thing [string] : t\n", read( 'b' )
    assert_reloads_the_same %w[a b], %w[one two]
  end

  def test_saving_twice_after_a_change_is_stable
    load_file 'a', "app [can] :\n  n [int] : 1\n"
    gloo 'put 2 into app.n', 'create app.k as int : 3', 'save app'
    first = read( 'a' )
    gloo 'save app'
    assert_equal first, read( 'a' )
    refute Gloo::Persist::FileSaver.new( @engine, path( 'a' ), nil,
                                         @engine.persist_man.maps.last.source_doc ).dirty?
  end


  # ---------------------------------------------------------------------
  #    New top-level objects
  # ---------------------------------------------------------------------

  def test_a_bare_save_leaves_out_a_new_top_level_object_and_warns
    text = "app [can] :\n  n [int] : 1\n"
    load_file 'a', text
    gloo 'create notes as can', "create notes.first as string : remember this"
    warnings = capture_warnings { gloo 'save' }
    assert_equal text, read( 'a' )
    assert_includes warnings, 'Not saved (no file yet): notes. Use save notes.'
  end

  def test_a_bare_save_names_every_new_top_level_object
    load_file 'a', "app [can] :\n"
    gloo 'create one as can', 'create two as can'
    warnings = capture_warnings { gloo 'save' }
    assert_includes warnings, 'Not saved (no file yet): one, two. Use save {name} for each.'
  end

  def test_once_saved_a_new_top_level_object_is_an_open_file
    load_file 'a', "app [can] :\n"
    # Typed at the prompt, a new file goes in the working folder.
    Dir.chdir( @dir ) { gloo 'create notes as can', 'save notes' }
    warnings = capture_warnings { gloo 'save' }
    assert_equal [], warnings
    assert File.exist?( path( 'notes' ) )
  end

  def test_a_bare_save_with_nothing_new_does_not_warn
    load_file 'a', "app [can] :\n"
    assert_equal [], capture_warnings { gloo 'save' }
  end

end
