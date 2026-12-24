require 'test_helper'

class AliasTest < BaseEngineTest

  def test_the_typename
    assert_equal 'alias', Gloo::Objs::Alias.typename
  end

  def test_the_short_typename
    assert_equal 'ln', Gloo::Objs::Alias.short_typename
  end

  def test_doc_data
    data = Gloo::Objs::Alias.doc_data
    assert_equal Gloo::Objs::Alias.typename, data[:name]
    assert_equal Gloo::Objs::Alias.short_typename, data[:shortcut]
  end

  def test_find_type
    assert @dic.find_obj( 'alias' )
    assert @dic.find_obj( 'ALIAS' )
    assert @dic.find_obj( 'ln' )
    assert @dic.find_obj( 'LN' )
  end

  def test_alias_resolve_message
    o = @engine.parser.parse_immediate 'create s as string : up'
    o.run
    o = @engine.parser.parse_immediate 'create ln as alias : s'
    o.run
    o = @engine.parser.parse_immediate 'tell ln* to resolve'
    o.run
    assert_equal true, @engine.heap.it.value

    o = @engine.parser.parse_immediate "put 'x' into ln*"
    o.run
    o = @engine.parser.parse_immediate 'tell ln* to resolve'
    o.run
    assert_equal false, @engine.heap.it.value
  end

  def test_show_value_of_alias
    o = @engine.parser.parse_immediate 'create s as string : up'
    o.run
    str = @engine.heap.root.children.first
    assert_equal 'up', str.value
    o = @engine.parser.parse_immediate 'create ln as alias : s'
    o.run

    @engine.log.quiet = true
    o = @engine.parser.parse_immediate "show ln*"
    o.run
    assert_equal 's', @engine.heap.it.value
  end

  def test_show_value_in_referenced_obj
    o = @engine.parser.parse_immediate 'create s as string : up'
    o.run
    str = @engine.heap.root.children.first
    assert_equal 'up', str.value
    o = @engine.parser.parse_immediate 'create ln as alias : s'
    o.run

    @engine.log.quiet = true
    o = @engine.parser.parse_immediate "show ln"
    o.run
    assert_equal 'up', @engine.heap.it.value
  end

  def test_putting_value_in_referenced_obj
    o = @engine.parser.parse_immediate 'create s as string : up'
    o.run
    str = @engine.heap.root.children.first
    assert_equal 'up', str.value
    o = @engine.parser.parse_immediate 'create ln as alias : s'
    o.run

    o = @engine.parser.parse_immediate "put 'down' into ln"
    o.run
    assert_equal 'down', str.value
  end

  def test_up_msg_ln_to_string
    o = @engine.parser.parse_immediate 'create s as string : up'
    o.run
    str = @engine.heap.root.children.first
    assert_equal 'up', str.value
    o = @engine.parser.parse_immediate 'create ln as alias : s'
    o.run

    o = @engine.parser.parse_immediate 'tell ln to up'
    o.run
    assert_equal 'UP', str.value
  end

  def test_that_it_not_is_a_container
    o = Gloo::Objs::Alias.new @engine
    refute o.is_container?
  end

  def test_path_through_alias_to_missing_object
    @engine.parser.run 'create ln as alias : no.such.obj'
    ln = @engine.heap.root.find_child( 'ln' )
    assert_nil ln.find_child( 'x' )
    assert_nil Gloo::Core::Pn.new( @engine, 'ln.x' ).resolve

    @engine.parser.run 'put 1 into ln.x'
    assert @engine.error?
  end


  # ---------------------------------------------------------------------
  #    ^ in an alias: from where the alias is written
  # ---------------------------------------------------------------------

  #
  # Two places with an x and a script, and an alias in the first.
  #
  def make_places( target )
    @engine.parser.run 'create a as can'
    @engine.parser.run 'create a.x as string : "a x"'
    @engine.parser.run 'create a.b as can'
    @engine.parser.run 'create a.b.x as string : "b x"'
    @engine.parser.run "create a.b.ln as alias : #{target}"
    @engine.parser.run 'create other as can'
    @engine.parser.run 'create other.x as string : "other x"'
    @engine.parser.run 'create other.s as script : "show a.b.ln"'
  end

  #
  # The object the alias points to.
  #
  def target
    return Gloo::Core::Pn.new( @engine, 'a.b.ln' ).resolve
  end

  def test_here_is_the_container_the_alias_is_in
    make_places '^.x'
    @engine.parser.run 'run other.s'
    assert_equal 'b x', @engine.heap.it.value
  end

  def test_each_caret_goes_up_a_level
    make_places '^^.x'
    @engine.parser.run 'run other.s'
    assert_equal 'a x', @engine.heap.it.value
  end

  def test_here_works_with_no_script_running
    make_places '^^.x'
    assert_equal 'a.x', target.pn
  end

  def test_nearest_of_a_type_starts_from_the_alias
    make_places '^[can].x'
    assert_equal 'a.b.x', target.pn
  end

  def test_nearest_alias_is_not_the_alias_itself
    make_places '^[alias].x'
    assert_nil target
  end

  def test_an_alias_to_an_alias_each_from_its_own_place
    make_places '^^.next'
    @engine.parser.run 'create a.next as alias : ^.x'
    assert_equal 'a.x', target.pn
  end

  def test_past_the_root_finds_nothing
    make_places '^^^^^.x'
    assert_nil target
  end

  def test_a_child_through_the_alias
    make_places '^^.b'
    assert_equal 'b x', Gloo::Core::Pn.new( @engine, 'a.b.ln.x' ).resolve.value
  end

  def test_resolve_measures_from_the_alias
    make_places '^.x'
    @engine.parser.run 'tell a.b.ln* to resolve'
    assert_equal true, @engine.heap.it.value
    @engine.parser.run "put '^.nope' into a.b.ln*"
    @engine.parser.run 'tell a.b.ln* to resolve'
    assert_equal false, @engine.heap.it.value
  end

  def test_create_through_an_alias_with_here
    make_places '^^.made'
    @engine.parser.run 'create a.b.ln* as string : new'
    assert_equal 'new', Gloo::Core::Pn.new( @engine, 'a.made' ).resolve.value
  end

  def test_reading_an_alias_leaves_its_value_as_written
    make_places '^^.x'
    target
    assert_equal '^^.x', Gloo::Core::Pn.new( @engine, 'a.b.ln*' ).resolve.value
  end

end
