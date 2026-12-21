require 'test_helper'

class JsonTest < BaseEngineTest

  def test_the_typename
    assert_equal 'json', Gloo::Objs::Json.typename
  end

  def test_the_short_typename
    assert_equal 'json', Gloo::Objs::Json.short_typename
  end

  def test_doc_data
    data = Gloo::Objs::Json.doc_data
    assert_equal Gloo::Objs::Json.typename, data[:name]
    assert_equal Gloo::Objs::Json.short_typename, data[:shortcut]
  end

  def test_find_type
    assert @dic.find_obj( 'json' )
    assert @dic.find_obj( 'JSON' )
  end

  def test_setting_the_value
    o = Gloo::Objs::Json.new @engine
    o.set_value( '{"title":"JSON data"}' )
    assert_equal '{"title":"JSON data"}', o.value
  end

  def test_messages
    msgs = Gloo::Objs::Json.messages
    assert msgs
    assert msgs.include?( 'get' )
    assert msgs.include?( 'parse' )
    assert msgs.include?( 'pretty' )
  end

  def test_getting_json_value
    o = @engine.parser.parse_immediate "create j as json"
    o.run
    j = @engine.heap.root.children.first
    j.set_value "{\"title\":\"BOO\"}"
    o = @engine.parser.parse_immediate 'tell j to get "title"'
    o.run
    assert_equal 'BOO', @engine.heap.it.value
  end

  def test_get_value_in_json
    json = "{\"title\":\"BOO\"}"
    value = Gloo::Objs::Json.get_value_in_json json, "title"
    assert_equal 'BOO', value
  end

  def test_get_value_in_json_sub
    json = "{\"title\":\"BOO\",\"sub\":{\"msg\":\"Got it\"}}"
    value = Gloo::Objs::Json.get_value_in_json json, "sub.msg"
    assert_equal 'Got it', value
  end

  def test_get_value_in_json_not_found
    json = "{\"title\":\"BOO\",\"sub\":{\"msg\":\"Got it\"}}"
    value = Gloo::Objs::Json.get_value_in_json json, "substrate"
    refute value

    value = Gloo::Objs::Json.get_value_in_json json, "sub.nothere"
    refute value
  end

  def test_convert_obj_to_hash
    i = @engine.parser.parse_immediate 'create c as can'
    i.run
    i = @engine.parser.parse_immediate 'create c.name as string : hello'
    i.run
    i = @engine.parser.parse_immediate 'create c.count as int : 3'
    i.run

    obj = @engine.heap.root.children.first
    h = Gloo::Objs::Json.convert_obj_to_hash( obj )
    assert h.is_a?( Hash )
    assert_equal 'hello', h[ 'name' ]
    assert_equal 3, h[ 'count' ]
  end

  def test_pretty_sets_it
    @engine.parser.run 'create j as json'
    j = @engine.heap.root.children.first
    j.set_value '{"a":1}'
    @engine.parser.run 'tell j to pretty'
    assert_equal "{\n  \"a\": 1\n}", @engine.heap.it.value
    assert_equal j.value, @engine.heap.it.value
  end

  def test_set_with_no_source_sets_it_false
    @engine.parser.run 'create j as json'
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell j to set'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_set_with_missing_source_sets_it_false
    @engine.parser.run 'create j as json'
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell j to set no.such.obj'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_get_with_no_path_is_a_syntax_error
    @engine.parser.run 'create j as json'
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell j to get'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_pretty_of_invalid_json_is_an_error
    @engine.heap.it.set_to 'before'
    @engine.parser.run "create j as json : '{bad'"
    @engine.parser.run 'tell j to pretty'
    assert @engine.error?
    assert_includes @engine.heap.error.value.to_s, 'Could not parse the JSON in j:'
    assert_equal false, @engine.heap.it.value
  end

  def test_get_from_invalid_json_is_an_error
    @engine.heap.it.set_to 'before'
    @engine.parser.run "create j as json : '{bad'"
    @engine.parser.run "tell j to get 'a'"
    assert @engine.error?
    assert_includes @engine.heap.error.value.to_s, 'Could not parse the JSON in j:'
    assert_equal false, @engine.heap.it.value
  end

  def test_parse_sets_it_true
    @engine.parser.run %q(create j as json : '{"a":1}')
    @engine.parser.run 'create d as can'
    @engine.parser.run 'tell j to parse d'
    refute @engine.error?
    assert_equal true, @engine.heap.it.value
    assert_equal 1, @engine.heap.root.find_child( 'd' ).find_child( 'a' ).value
  end

  def test_parse_of_invalid_json_is_an_error_and_sets_it_false
    @engine.parser.run "create j as json : '{bad'"
    @engine.parser.run 'create d as can'
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell j to parse d'
    assert_includes @engine.heap.error.value, 'Could not parse the JSON in j:'
    assert_equal false, @engine.heap.it.value
  end

  def test_parse_into_a_missing_destination_sets_it_false
    @engine.parser.run %q(create j as json : '{"a":1}')
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell j to parse no.such.obj'
    assert_equal Gloo::Core::NotFound.object( 'no.such.obj' ), @engine.heap.error.value
    assert_equal false, @engine.heap.it.value
  end

  def test_parse_with_no_destination_sets_it_false
    @engine.parser.run %q(create j as json : '{"a":1}')
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell j to parse'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_get_value_through_a_plain_value_is_nil
    json = '{"a":1,"list":["x","y"]}'
    assert_nil Gloo::Objs::Json.get_value_in_json( json, 'a.b' )
    assert_equal 'y', Gloo::Objs::Json.get_value_in_json( json, 'list.1' )
    assert_nil Gloo::Objs::Json.get_value_in_json( json, 'list.z' )
  end


  # ---------------------------------------------------------------------
  #    Arrays, both ways
  # ---------------------------------------------------------------------

  def test_parse_keeps_plain_values_in_arrays
    parse_into '{"tags": ["a", "b"], "n": [1, 2.5, true, null]}'
    assert_equal 'array', at( 'd.tags' ).type_display
    assert_equal %w[a b], at( 'd.tags' ).children.map( &:value )
    assert_equal [ 1, 2.5, true, nil ], at( 'd.n' ).children.map( &:value )
  end

  def test_parse_mixed_and_nested_arrays
    parse_into '{"m": [1, {"a": 2}, [3, 4]], "people": [{"name": "Ann"}, {"name": "Bo"}]}'
    assert_equal 1, at( 'd.m.0' ).value
    assert_equal 2, at( 'd.m.1.a' ).value
    assert_equal 'array', at( 'd.m.2' ).type_display
    assert_equal 4, at( 'd.m.-1.1' ).value
    assert_equal 'Bo', at( 'd.people.1.name' ).value
  end

  def test_parsing_again_replaces_an_array
    parse_into '{"tags": ["a", "b", "c"]}'
    parse_into '{"tags": ["x"]}', create: false
    assert_equal [ 'x' ], at( 'd.tags' ).children.map( &:value )
  end

  def test_a_declared_container_is_filled_by_name
    @engine.parser.run 'create d as can'
    @engine.parser.run 'create d.tags as can'
    parse_into '{"tags": ["a", "b"]}', create: false
    assert_equal 'container', at( 'd.tags' ).type_display
    assert_equal 'b', at( 'd.tags.1' ).value
  end

  def test_an_array_becomes_a_json_array
    @engine.parser.run 'create c as can'
    @engine.parser.run 'create c.list as array'
    @engine.parser.run "tell c.list to add 'a'"
    @engine.parser.run 'tell c.list to add 2'
    @engine.parser.run "tell c.list to add_new 'can'"
    @engine.parser.run 'create c.list.2.x : y'
    @engine.parser.run 'create c.nums as can'
    @engine.parser.run 'create c.nums.0 : zero'
    h = Gloo::Objs::Json.convert_obj_to_hash( at( 'c' ) )
    assert_equal( { 'list' => [ 'a', 2, { 'x' => 'y' } ], 'nums' => { '0' => 'zero' } }, h )
  end

  def test_an_empty_container_is_an_object
    @engine.parser.run 'create c as can'
    @engine.parser.run 'create c.empty as can'
    @engine.parser.run 'create c.none as array'
    assert_equal( { 'empty' => {}, 'none' => [] }, Gloo::Objs::Json.convert_obj_to_hash( at( 'c' ) ) )
  end

  def test_parse_then_set_round_trips
    text = '{"n": 41, "tags": ["a", "b"], "people": [{"name": "Ann", "kids": []}], "m": [[1], {}], "x": null}'
    parse_into text
    @engine.parser.run 'create out as json'
    @engine.parser.run 'tell out to set d'
    assert_equal JSON.parse( text ), JSON.parse( at( 'out' ).value )
  end

  # ---------------------------------------------------------------------
  #    A value and children: _value
  # ---------------------------------------------------------------------

  def test_a_value_and_children_writes_value_first
    @engine.parser.run 'create d as can'
    @engine.parser.run "create d.doc as string : 'notes.md'"
    @engine.parser.run "create d.doc.title : T"
    h = Gloo::Objs::Json.convert_obj_to_hash( at( 'd' ) )
    assert_equal( { 'doc' => { '_value' => 'notes.md', 'title' => 'T' } }, h )
    assert_equal '_value', h[ 'doc' ].keys.first
  end

  def test_only_a_value_or_only_children_has_no_value_key
    @engine.parser.run 'create d as can'
    @engine.parser.run "create d.s as string : 'x'"
    @engine.parser.run 'create d.c as can'
    @engine.parser.run 'create d.c.k : 1'
    @engine.parser.run 'create d.n as int : 0'
    @engine.parser.run 'create d.n.k : 1'
    h = Gloo::Objs::Json.convert_obj_to_hash( at( 'd' ) )
    assert_equal( { 's' => 'x', 'c' => { 'k' => '1' }, 'n' => { '_value' => 0, 'k' => '1' } }, h )
  end

  def test_parse_reads_value_back
    parse_into '{"doc": {"_value": "notes.md", "title": "T"}, "_value": 7}'
    assert_equal 'notes.md', at( 'd.doc' ).value
    assert_nil at( 'd.doc._value' )
    assert_equal 'T', at( 'd.doc.title' ).value
    assert_equal 7, at( 'd' ).value
  end

  def test_value_and_children_round_trip
    text = '{"doc": {"_value": "notes.md", "title": "T"}, "plain": 3}'
    parse_into text
    @engine.parser.run 'create out as json'
    @engine.parser.run 'tell out to set d'
    assert_equal JSON.parse( text ), JSON.parse( at( 'out' ).value )
  end

  def test_value_for_an_array_is_warned_about
    @engine.parser.run 'create d as can'
    @engine.parser.run 'create d.list as array'
    warnings = capture_warnings { parse_into '{"list": {"_value": 1}}', create: false }
    refute_empty warnings
    assert_equal 0, at( 'd.list' ).child_count
  end

  def test_get_with_a_missing_object_is_reported
    @engine.parser.parse_immediate( %q(create j as json : '{"a": 1}') ).run
    assert_missing_param_reported 'j', 'get'
  end

  private

  #
  # Parse the JSON into d (created first, unless told not to).
  #
  def parse_into( text, create: true )
    @engine.parser.run 'create d as can' if create
    j = @engine.heap.root.find_child( 'j' )
    j ||= @engine.factory.create( { :name => 'j', :type => 'json', :value => nil, :parent => @engine.heap.root } )
    j.set_value( text )
    @engine.parser.run 'tell j to parse d'
    assert_equal true, @engine.heap.it.value
  end

  def at( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve
  end
end
