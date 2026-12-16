require 'test_helper'

class DataTreeTest < BaseEngineTest

  def setup
    super
    @json = Gloo::Convert::DataTree.new( @engine )
    @text = Gloo::Convert::DataTree.new( @engine, items: :string )
  end

  # ---------------------------------------------------------------------
  #    Data to objects, creating children
  # ---------------------------------------------------------------------

  def test_fill_creates_the_shapes
    d = can( 'd' )
    @json.fill( d, { 'n' => 41, 'tags' => %w[a b], 'sub' => { 'x' => true }, 'nil' => nil } )
    assert_equal 'untyped', at( 'd.n' ).type_display
    assert_equal 41, at( 'd.n' ).value
    assert_equal 'array', at( 'd.tags' ).type_display
    assert_equal 'b', at( 'd.tags.1' ).value
    assert_equal 'container', at( 'd.sub' ).type_display
    assert_equal true, at( 'd.sub.x' ).value
    assert_nil at( 'd.nil' ).value
  end

  def test_nested_and_mixed_lists
    d = can( 'd' )
    @json.fill( d, { 'm' => [ 1, { 'a' => 2 }, [ 3, 4 ] ] } )
    assert_equal 1, at( 'd.m.0' ).value
    assert_equal 2, at( 'd.m.1.a' ).value
    assert_equal 4, at( 'd.m.2.1' ).value
    assert_equal 'array', at( 'd.m.2' ).type_display
  end

  def test_string_items_hold_text
    d = can( 'd' )
    @text.fill( d, { 'n' => 3, 'when' => Date.new( 2026, 1, 2 ), 'at' => Time.utc( 2026, 1, 2, 9, 30 ), 'l' => [ 1 ] } )
    assert_equal 'string', at( 'd.n' ).type_display
    assert_equal '3', at( 'd.n' ).value
    assert_equal '2026-01-02', at( 'd.when' ).value
    assert_equal '2026-01-02 09:30:00 UTC', at( 'd.at' ).value
    assert_equal 'string', at( 'd.l.0' ).type_display
  end

  def test_an_existing_array_is_replaced_and_announced_once
    d = can( 'd' )
    @engine.parser.run 'create d.tags as array'
    @engine.parser.run "tell d.tags to add ('old')"
    heard = listen
    @json.fill( d, { 'tags' => %w[a b c] } )
    assert_equal %w[a b c], at( 'd.tags' ).children.map( &:value )
    assert_equal 1, heard.count { |o| o.equal?( at( 'd.tags' ) ) }
  end

  def test_a_declared_container_is_filled_by_position_name
    d = can( 'd' )
    @engine.parser.run 'create d.tags as can'
    @json.fill( d, { 'tags' => %w[a b] } )
    assert_equal 'container', at( 'd.tags' ).type_display
    assert_equal %w[0 1], at( 'd.tags' ).children.map( &:name )
  end

  # ---------------------------------------------------------------------
  #    Data to objects, existing children only
  # ---------------------------------------------------------------------

  def test_existing_fills_only_whats_there_recursively
    d = can( 'd' )
    @engine.parser.run 'create d.name as string'
    @engine.parser.run 'create d.server as can'
    @engine.parser.run 'create d.server.port as int'
    @engine.parser.run 'create d.hosts as array'
    @text.fill( d, { 'name' => 'App', 'other' => 1, 'server' => { 'port' => 8080, 'host' => 'x' },
                     'hosts' => %w[a b] }, existing: true )
    assert_equal 'App', at( 'd.name' ).value
    assert_nil at( 'd.other' )
    assert_equal 8080, at( 'd.server.port' ).value
    assert_nil at( 'd.server.host' )
    assert_equal %w[a b], at( 'd.hosts' ).children.map( &:value )
  end

  def test_existing_warns_and_skips_a_mismatch
    d = can( 'd' )
    @engine.parser.run "create d.name as string : 'keep'"
    @engine.parser.run 'create d.server as can'
    @engine.parser.run 'create d.hosts as array'
    warnings = capture_warnings do
      @text.fill( d, { 'name' => { 'x' => 1 }, 'server' => 'plain', 'hosts' => 'one' }, existing: true )
    end
    assert_equal 3, warnings.size
    assert_includes warnings.first, "'d.name' is a plain value here but a block of values in the data"
    assert_equal 'keep', at( 'd.name' ).value
  end

  def test_an_array_never_takes_a_plain_value
    d = can( 'd' )
    @engine.parser.run 'create d.hosts as array'
    warnings = capture_warnings { @json.fill( d, { 'hosts' => 'one' } ) }
    assert_equal 1, warnings.size
  end

  # ---------------------------------------------------------------------
  #    Objects to data
  # ---------------------------------------------------------------------

  def test_round_trip_of_json_data
    data = { 'n' => 41, 'f' => 1.5, 'b' => false, 'tags' => %w[a b],
             'people' => [ { 'name' => 'Ann' } ], 'm' => [ [ 1 ], [] ], 'sub' => { 'x' => nil } }
    d = can( 'd' )
    @json.fill( d, data )
    assert_equal data, @json.data_of( d )
  end

  def test_old_data_keeps_types_keys_and_order
    old = { 'title' => 'T', 'n' => 3, 'on' => true, 'when' => Date.new( 2026, 1, 2 ),
            'at' => Time.utc( 2026, 1, 2, 9, 30 ), 'tags' => [ 1, 'b' ], 'keep' => 'x' }
    d = can( 'd' )
    @text.fill( d, old.reject { |k, _| k == 'keep' } )
    result = @text.data_of( d, old )
    assert_equal old, result
    assert_equal old.keys, result.keys
    assert_same old[ 'tags' ][ 0 ], result[ 'tags' ][ 0 ]
  end

  def test_a_changed_value_keeps_its_type_when_it_fits
    old = { 'n' => 3, 'on' => true, 'when' => Date.new( 2026, 1, 2 ), 's' => 'a', 'note' => 3 }
    d = can( 'd' )
    @text.fill( d, old )
    @engine.parser.run "put '4' into d.n"
    @engine.parser.run "put 'false' into d.on"
    @engine.parser.run "put '2026-02-03' into d.when"
    @engine.parser.run "put 'b' into d.s"
    @engine.parser.run "put 'three' into d.note"
    result = @text.data_of( d, old )
    assert_equal( { 'n' => 4, 'on' => false, 'when' => Date.new( 2026, 2, 3 ), 's' => 'b', 'note' => 'three' }, result )
  end

  def test_a_changed_list_matches_old_items_by_position
    old = { 'l' => [ 1, 2 ] }
    d = can( 'd' )
    @text.fill( d, old )
    @engine.parser.run "tell d.l to add ('3')"
    @engine.parser.run "put '5' into d.l.0"
    assert_equal( { 'l' => [ 5, 2, '3' ] }, @text.data_of( d, old ) )
  end

  def test_existing_keeps_old_data_on_a_mismatch
    old = { 'server' => { 'port' => 1 }, 'name' => 'x' }
    d = can( 'd' )
    @engine.parser.run "create d.server as string : 'flat'"
    @engine.parser.run "create d.name as string : 'y'"
    warnings = capture_warnings { @result = @text.data_of( d, old, existing: true ) }
    assert_equal 1, warnings.size
    assert_equal( { 'server' => { 'port' => 1 }, 'name' => 'y' }, @result )
  end

  def test_typed_value
    t = Gloo::Convert::DataTree
    assert_equal 4, t.typed_value( 3, '4' )
    assert_equal '3 # note', t.typed_value( 3, '3 # note' )
    assert_equal 'abc', t.typed_value( 3, 'abc' )
    assert_equal 'x', t.typed_value( 'a', 'x' )
    assert_equal Time.utc( 2026, 1, 2, 10, 0 ), t.typed_value( Time.utc( 2026, 1, 2, 9, 30 ), '2026-01-02 10:00:00 UTC' )
  end

  private

  def can( name )
    @engine.parser.run "create #{name} as can"
    return at( name )
  end

  def at( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve
  end

  #
  # Listen as a running app; what it hears.
  #
  def listen
    heard = []
    app = @engine.factory.create_can( 'app', @engine.heap.root )
    app.define_singleton_method( :start ) {}
    app.define_singleton_method( :stop ) {}
    app.define_singleton_method( :value_changed ) { |o| heard << o }
    @engine.start_running_app( app )
    return heard
  end

end
