require 'test_helper'

class HereTest < BaseEngineTest

  def test_includes_here_ref
    o = Gloo::Core::Pn.new @engine, 'abc'
    refute Gloo::Core::Here.includes_here_ref?( o.elements )

    o = Gloo::Core::Pn.new @engine, 'z.y.x'
    refute Gloo::Core::Here.includes_here_ref?( o.elements )

    o = Gloo::Core::Pn.new @engine, '^^.zyx'
    assert Gloo::Core::Here.includes_here_ref?( o.elements )

    o = Gloo::Core::Pn.new @engine, '^.one.two'
    assert Gloo::Core::Here.includes_here_ref?( o.elements )
  end

  def test_here_ref_in_script
    @engine.parser.run 'create c as can'
    @engine.parser.run 'create c.x as int : 3'
    @engine.parser.run 'create c.s as script : "show ^.x + 2"'
    @engine.parser.run 'run c.s'
    assert_equal 5, @engine.heap.it.value
  end

  def test_here_ref_in_script_two_levels
    @engine.parser.run 'create a as can'
    @engine.parser.run 'create a.c as can'
    @engine.parser.run 'create a.x as int : 3'
    @engine.parser.run 'create a.c.s as script : "show ^^.x + 4"'
    @engine.parser.run 'run a.c.s'
    assert_equal 7, @engine.heap.it.value
  end

  #
  # Regression: a script defined directly under root referencing a
  # root-level sibling via ^ used to blow the stack, since Obj#pn
  # returned the literal string "root" when called on root itself,
  # producing a leading-dot path that Pn#get_parent couldn't resolve.
  #
  def test_here_ref_in_script_at_root
    @engine.parser.run 'create x as int : 3'
    @engine.parser.run 'create s as script : "show ^.x + 2"'
    @engine.parser.run 'run s'
    assert_equal 5, @engine.heap.it.value
  end

  def test_here_ref_outside_a_script_finds_nothing
    @engine.parser.run 'create x as int : 3'
    assert_nil Gloo::Core::Pn.new( @engine, '^.x' ).resolve
    refute Gloo::Core::Pn.new( @engine, '^.x' ).exists?
  end

  def test_here_ref_past_the_root_finds_nothing
    @engine.parser.run 'create x as int : 3'
    @engine.parser.run 'create s as script : "show ^^^^.x"'
    @engine.parser.run 'run s'
    # show of a reference that finds nothing fails, so it is false
    assert_equal false, @engine.heap.it.value
  end


  # ---------------------------------------------------------------------
  #    ^[type]: up to the nearest object of a type
  # ---------------------------------------------------------------------

  def test_nearest_type_is_recognised
    assert_equal 'document', Gloo::Core::Here.nearest_type( '^[document]' )
    assert_equal 'can', Gloo::Core::Here.nearest_type( '^[CAN]' )
    assert_nil Gloo::Core::Here.nearest_type( '^^' )
    assert_nil Gloo::Core::Here.nearest_type( '^[]' )
    assert_nil Gloo::Core::Here.nearest_type( '^[a b]' )
  end

  def test_climbs_to_the_nearest_of_the_type
    make_doc
    @engine.parser.run 'create doc.panel.inner.s as script : "show ^[repeat].title"'
    @engine.parser.run 'run doc.panel.inner.s'
    assert_equal 'Book A', @engine.heap.it.value
  end

  def test_the_short_typename_works
    make_doc
    @engine.parser.run 'create doc.panel.inner.s as script : "show ^[can].mark"'
    @engine.parser.run 'create doc.panel.inner.mark as string : "inner"'
    @engine.parser.run 'run doc.panel.inner.s'
    # The nearest can is the script's own parent.
    assert_equal 'inner', @engine.heap.it.value
  end

  def test_the_long_typename_works
    make_doc
    @engine.parser.run 'create doc.panel.inner.mark as string : "inner"'
    @engine.parser.run 'create doc.panel.inner.s as script : "show ^[container].mark"'
    @engine.parser.run 'run doc.panel.inner.s'
    assert_equal 'inner', @engine.heap.it.value
  end

  def test_the_type_ignores_case
    make_doc
    @engine.parser.run 'create doc.panel.inner.s as script : "show ^[REPEAT].title"'
    @engine.parser.run 'run doc.panel.inner.s'
    assert_equal 'Book A', @engine.heap.it.value
  end

  def test_the_object_itself_counts
    make_doc
    @engine.parser.run 'create doc.panel.inner.s as script : ""'
    s = @engine.heap.root.find_child( 'doc' ).find_child( 'panel' ).find_child( 'inner' ).find_child( 's' )
    assert_same s, Gloo::Core::Here.nearest_of_type( s, 'script' )
    assert_same s.parent, Gloo::Core::Here.nearest_of_type( s, 'can' )
    assert_nil Gloo::Core::Here.nearest_of_type( s, 'timer' )
  end

  def test_the_reference_alone_is_the_object
    make_doc
    @engine.parser.run 'create doc.panel.inner.s as script : "check ^[repeat] for contains?"'
    @engine.parser.run 'run doc.panel.inner.s'
    assert_equal true, @engine.heap.it.value
  end

  def test_put_into_the_nearest_of_a_type
    make_doc
    @engine.parser.run %q(create doc.panel.inner.s as script : "put 'Book B' into ^[repeat].title")
    @engine.parser.run 'run doc.panel.inner.s'
    assert_equal 'Book B', @engine.heap.root.find_child( 'doc' ).find_child( 'title' ).value
  end

  def test_no_object_of_the_type_is_not_found
    make_doc
    @engine.parser.run 'create doc.panel.inner.s as script : "show ^[timer].x"'
    errors = capture_errors { @engine.parser.run 'run doc.panel.inner.s' }
    assert_equal 1, errors.size
    assert_includes errors.first, "'^[timer].x' was not found"
  end

  def test_outside_a_script_finds_nothing
    make_doc
    assert_nil Gloo::Core::Pn.new( @engine, '^[repeat].title' ).resolve
  end

  def test_in_an_alias
    make_doc
    @engine.parser.run 'create doc.panel.inner.t as alias : "^[repeat].title"'
    @engine.parser.run 'create doc.panel.inner.s as script : "show ^.t"'
    @engine.parser.run 'run doc.panel.inner.s'
    assert_equal 'Book A', @engine.heap.it.value
  end

  def test_malformed_nearest_is_recognised
    [ '^[can', '^[', '^[]', '^[can.x' ].each do |e|
      assert Gloo::Core::Here.malformed_nearest?( e ), e
    end
    [ '^[can]', '^^', '^', 'name' ].each do |e|
      refute Gloo::Core::Here.malformed_nearest?( e ), e
    end
  end

  def test_a_malformed_reference_is_a_syntax_error_and_climbs_nowhere
    # ^[cann has 6 characters: it used to climb 6 parents.
    make_doc
    @engine.parser.run %q(create doc.panel.inner.s as script : "put 'x' into ^[repeat.title")
    errors = capture_errors { @engine.parser.run 'run doc.panel.inner.s' }
    assert_includes errors.first, format( Gloo::Core::Here::BAD_NEAREST_ERR, '^[repeat' )
    assert_equal 'Book A', @engine.heap.root.find_child( 'doc' ).find_child( 'title' ).value
  end

  def test_an_empty_type_is_a_syntax_error
    make_doc
    @engine.parser.run 'create doc.panel.inner.s as script : "show ^[].title"'
    errors = capture_errors { @engine.parser.run 'run doc.panel.inner.s' }
    assert_includes errors.first, format( Gloo::Core::Here::BAD_NEAREST_ERR, '^[]' )
  end

  private

  #
  # doc, a repeat, with a title, and a can two levels down:
  # doc.panel.inner.
  #
  def make_doc
    @engine.parser.run 'create doc as repeat'
    @engine.parser.run 'create doc.title as string : "Book A"'
    @engine.parser.run 'create doc.panel as can'
    @engine.parser.run 'create doc.panel.inner as can'
  end

end
