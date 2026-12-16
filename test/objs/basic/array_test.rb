require 'test_helper'
require 'tmpdir'

class ArrayTest < BaseEngineTest

  def setup
    super
    @dir = Dir.mktmpdir
  end

  def teardown
    FileUtils.remove_entry @dir
    super
  end

  # ---------------------------------------------------------------------
  #    The type
  # ---------------------------------------------------------------------

  def test_the_typenames
    assert_equal 'array', Gloo::Objs::Array.typename
    assert_equal 'arr', Gloo::Objs::Array.short_typename
    assert_same Gloo::Objs::Array, @dic.find_obj( 'array' )
    assert_same Gloo::Objs::Array, @dic.find_obj( 'ARR' )
  end

  def test_doc_data
    data = Gloo::Objs::Array.doc_data
    assert_equal 'array', data[ :name ]
    assert_equal 'arr', data[ :shortcut ]
  end

  def test_an_array_is_a_kind_of_container
    assert run_and_find( 'create c as array' ).is_container?
    assert Gloo::Objs::Container.messages.all? { |m| Gloo::Objs::Array.messages.include?( m ) }
  end

  def test_rubys_array_is_still_rubys_inside_gloo_objs
    # The type's class is Gloo::Objs::Array; code in Gloo::Objs that
    # means Ruby's Array says ::Array.
    assert_equal [ 'a' ], Gloo::Objs::Json.get_value_in_json( '{"x": [["a"]]}', 'x.0' )
  end

  # ---------------------------------------------------------------------
  #    Positions
  # ---------------------------------------------------------------------

  def test_items_are_named_by_position
    c = colors
    assert_equal %w[0 1 2], c.children.map( &:name )
    assert_equal 'red', value_at( 'c.0' )
    assert_equal 'blue', value_at( 'c.2' )
  end

  def test_negative_positions_count_from_the_end
    colors
    assert_equal 'blue', value_at( 'c.-1' )
    assert_equal 'green', value_at( 'c.-2' )
    assert_equal 'red', value_at( 'c.-3' )
  end

  def test_out_of_range_and_non_numbers_are_not_found
    c = colors
    [ '3', '-4', 'red', '1.5', '' ].each do |name|
      assert_nil c.find_child( name ), name
      refute c.contains_child?( name ), name
    end
  end

  def test_removing_an_item_renumbers_the_rest
    c = colors
    first = c.children.first
    c.remove_child( first )
    assert_equal %w[0 1], c.children.map( &:name )
    assert_equal 'green', value_at( 'c.0' )
  end

  def test_an_alias_follows_the_position
    c = colors
    @engine.parser.run 'create p as alias : c.0'
    c.remove_child( c.children.first )
    @engine.parser.run 'show p'
    assert_equal 'green', @engine.heap.it.value
  end

  def test_put_into_an_item
    colors
    @engine.parser.run "put 'teal' into c.1"
    @engine.parser.run "put 'pink' into c.-1"
    assert_equal %w[red teal pink], values( 'c' )
  end

  def test_child_exists_asks_about_a_position
    colors
    [ [ '0', true ], [ '-3', true ], [ '3', false ], [ 'red', false ] ].each do |pos, expected|
      @engine.parser.run "tell c to child_exists ('#{pos}')"
      assert_equal expected, @engine.heap.it.value, pos
    end
  end

  # ---------------------------------------------------------------------
  #    Creating items; no value of its own
  # ---------------------------------------------------------------------

  def test_create_appends_whatever_the_name
    colors
    @engine.parser.run "create c.anything as string : gold"
    @engine.parser.run "create c.0 as string : silver"
    assert_equal %w[red green blue gold silver], values( 'c' )
    assert_equal %w[0 1 2 3 4], run_and_find( 'show c' ).children.map( &:name )
  end

  def test_an_array_has_no_value_of_its_own
    c = colors
    errors = capture_errors { @engine.parser.run "put 'x' into c" }
    assert_includes errors.first, 'An array has no value of its own'
    assert_equal '', c.value.to_s
    assert_equal 3, c.child_count
  end

  # ---------------------------------------------------------------------
  #    Adding items
  # ---------------------------------------------------------------------

  def test_add_appends_an_untyped_item_keeping_its_type
    colors
    @engine.parser.run 'tell c to add (7)'
    assert_equal 'c.3', @engine.heap.it.value
    item = Gloo::Core::Pn.new( @engine, 'c.3' ).resolve
    assert_equal 'untyped', item.type_display
    assert_equal 7, item.value
  end

  def test_add_new_appends_an_empty_item_of_a_type
    colors
    @engine.parser.run "tell c to add_new ('can')"
    assert_equal 'c.3', @engine.heap.it.value
    @engine.parser.run 'create c.3.name : Ann'
    assert_equal 'Ann', value_at( 'c.-1.name' )
  end

  def test_insert_at_goes_before_the_position
    colors
    @engine.parser.run "tell c to insert_at (0 'first')"
    assert_equal 'c.0', @engine.heap.it.value
    @engine.parser.run "tell c to insert_at (-1 'before blue')"
    @engine.parser.run "tell c to insert_at (5 'last')"
    assert_equal [ 'first', 'red', 'green', 'before blue', 'blue', 'last' ], values( 'c' )
    assert_equal %w[0 1 2 3 4 5], Gloo::Core::Pn.new( @engine, 'c' ).resolve.children.map( &:name )
  end

  def test_insert_at_out_of_range_is_an_error
    colors
    errors = capture_errors { @engine.parser.run "tell c to insert_at (4 'x')" }
    assert_includes errors.first, 'out of range'
    assert_equal false, @engine.heap.it.value
    assert_equal 3, values( 'c' ).size
  end

  def test_split_list_replaces_the_items
    colors
    @engine.parser.run "create s as string : 'a,b'"
    @engine.parser.run "tell s to split_list (',' c)"
    assert_equal %w[a b], values( 'c' )
  end

  def test_sorting_renumbers_the_items
    colors
    @engine.parser.run 'tell c to sort'
    assert_equal %w[blue green red], values( 'c' )
    assert_equal 'blue', value_at( 'c.0' )
  end

  # ---------------------------------------------------------------------
  #    Loading
  # ---------------------------------------------------------------------

  def test_loading_item_lines
    load_text <<~GLOO
      book [can] :
        color [array] :
          red
          light blue
          [int] : 3
          "[x] done"
          ''
          : with colon
          [[🚹 Mark G. Graff]]
          [ ] buy milk
        people [arr] :
          [can] :
            name : Ann
          [can] :
            name : Bo
    GLOO
    items = @engine.heap.root.find_child( 'book' ).find_child( 'color' ).children
    assert_equal [ 'red', 'light blue', 3, '[x] done', '', 'with colon', '[[🚹 Mark G. Graff]]', '[ ] buy milk' ],
                 items.map( &:value )
    assert_equal %w[untyped untyped integer untyped untyped untyped untyped untyped],
                 items.map( &:type_display )
    assert_equal 'Bo', value_at( 'book.people.1.name' )
  end

  def test_a_single_word_bracket_is_a_type_even_when_unknown
    errors = capture_errors { load_text "c [array] :\n  [strng] : x\n" }
    assert_includes errors.first, "Unknown type 'strng'"
    assert_equal 'x', value_at( 'c.0' )
  end

  def test_a_bare_line_outside_an_array_is_still_a_name
    load_text "c [can] :\n  red\n"
    assert @engine.heap.root.find_child( 'c' ).find_child( 'red' )
  end

  def test_a_value_on_an_arrays_line_is_a_syntax_error
    errors = capture_errors { load_text "c [array] : oops\n  red\n" }
    assert_equal 1, errors.size
    assert_includes errors.first, 'An array has no value of its own'
    assert_equal [ 'red' ], values( 'c' )
  end

  def test_a_script_item_has_a_body
    load_text "c [array] :\n  [script] :\n    show 'hi'\n"
    assert_equal [ "show 'hi'" ], @engine.heap.root.find_child( 'c' ).children.first.value
  end

  private

  #
  # c: an array of red, green, blue (untyped).
  #
  def colors
    @engine.parser.run 'create c as array'
    %w[red green blue].each { |v| @engine.parser.run "create c.x : #{v}" }
    return @engine.heap.root.find_child( 'c' )
  end

  #
  # Run a command, then find the root object it names.
  #
  def run_and_find( cmd )
    @engine.parser.run cmd
    return @engine.heap.root.find_child( cmd.split[ 1 ] )
  end

  #
  # The value at a path.
  #
  def value_at( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve&.value
  end

  #
  # The values of an array's items.
  #
  def values( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve.children.map( &:value )
  end

  #
  # Write a file and load it.
  #
  def load_text( text )
    path = File.join( @dir, 'a.gloo' )
    File.write( path, text )
    @engine.persist_man.load( path )
  end

end
