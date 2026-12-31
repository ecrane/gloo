require 'test_helper'

class CreateTest < BaseEngineTest

  def test_the_keyword
    assert_equal 'create', Gloo::Verbs::Create.keyword
  end

  def test_the_keyword_shortcut
    assert_equal '`', Gloo::Verbs::Create.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Create.doc_data
    assert_equal Gloo::Verbs::Create.keyword, data[:name]
    assert_equal Gloo::Verbs::Create.keyword_shortcut, data[:shortcut]
  end

  def test_object_creation_default_type
    i = @engine.parser.parse_immediate '` x : 1'
    i.run
    assert_equal '1', @engine.heap.it.value
  end

  def test_object_creation_integer
    i = @engine.parser.parse_immediate '` x as integer : 1'
    i.run
    i = @engine.parser.parse_immediate 'show x'
    i.run
    assert_equal 1, @engine.heap.it.value
  end

  def test_object_creation
    @engine.parser.run 'create x as integer : 1'
    assert_equal 1, @engine.heap.root.child_count
    assert_equal 1, @engine.heap.root.children.first.value
  end

  def test_object_creation_without_name
    @engine.parser.run 'create'
    assert_equal 0, @engine.heap.root.child_count
    assert @engine.error?
    assert_equal Gloo::Verbs::Create::NO_NAME_ERR, @engine.heap.error.value
  end

  def test_object_creation_bad_path
    i = @engine.parser.parse_immediate '` x.y.z'
    i.run
    assert_equal 0, @engine.heap.root.child_count
  end

  def test_object_creation_with_alias
    assert_equal 0, @engine.heap.root.child_count

    i = @engine.parser.parse_immediate '` ln as alias : x'
    i.run
    assert_equal 1, @engine.heap.root.child_count

    i = @engine.parser.parse_immediate 'create ln* as string : "hello"'
    i.run
    s = @engine.heap.root.children.last
    assert s
    refute s.is_alias?
    assert_equal s.value, 'hello'
  end

  def test_create_with_missing_parent_is_an_error
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'create no.such.x as int : 1'
    assert @engine.error?
    assert_equal "Could not create 'no.such.x': Object 'no.such' was not found.",
      @engine.heap.error.value
    assert_equal false, @engine.heap.it.value
    assert_equal 0, @engine.heap.root.child_count
  end

  def test_create_with_unknown_type_creates_it_untyped
    @engine.parser.run 'create x as nosuchtype : 3'
    assert @engine.error?
    assert_equal Gloo::Core::Error::SYNTAX, @engine.heap.error.kind
    x = @engine.heap.root.find_child( 'x' )
    assert_equal 'untyped', x.type_display
    assert_equal '3', x.value
  end

  def test_create_it_is_an_error
    @engine.parser.run 'create c as can'
    @engine.parser.run "create c.x as string : 'ex'"
    @engine.parser.run "eval 'abc'"
    @engine.parser.run "create it as string"
    assert @engine.error?
    assert_includes @engine.heap.error.value, "it isn't an object and can't be created;"
    assert_equal 'abc', @engine.heap.it.value
  end

  def test_create_with_no_name_sets_it_false
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'create'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_a_parenthesised_name_creates_at_the_computed_path
    @engine.parser.run 'create list as can'
    @engine.parser.run 'create n as int : 3'
    @engine.parser.run 'create ( "list." + n ) as string : four'
    refute @engine.error?
    assert_equal 'four', @engine.heap.root.find_child( 'list' ).find_child( '3' ).value
  end

  def test_a_bad_name_points_to_the_parenthesised_form
    @engine.parser.run 'create list as can'
    @engine.parser.run 'create list.(n) as string'
    assert_includes @engine.heap.error.value, "put the whole path in parentheses"
  end

  def test_extra_words_after_the_name_are_an_error
    @engine.parser.run 'create list as can'
    @engine.parser.run 'create list.x + 1 as string'
    assert @engine.error?
    assert_includes @engine.heap.error.value, "'list.x + 1' isn't a name!"
    assert_equal 0, @engine.heap.root.find_child( 'list' ).child_count
  end

  def test_quoted_and_parenthesised_names_are_errors
    [ 'create "x" as string', 'create list.(n) as string' ].each do |cmd|
      @engine.heap.error.clear
      @engine.parser.run cmd
      assert @engine.error?, cmd
    end
  end

  def test_valid_names_still_work
    @engine.parser.run 'create list as can'
    [ 'create list.1 as string : ok', 'create list.2 : ok', 'create list.3', 'create list.put as string' ].each do |cmd|
      @engine.heap.error.clear
      @engine.parser.run cmd
      refute @engine.error?, cmd
    end
    assert_equal 4, @engine.heap.root.find_child( 'list' ).child_count
  end

  def test_create_through_an_alias_computes_the_path
    @engine.parser.run 'create list as can'
    @engine.parser.run 'create n as int : 3'
    @engine.parser.run 'create slot as alias'
    @engine.parser.run "put 'list.' + n into slot*"
    @engine.parser.run 'create slot* as string'
    refute @engine.error?
    assert @engine.heap.root.find_child( 'list' ).find_child( '3' )
  end

  # ---------------------------------------------------------------------
  #    Here (^) and context (@) paths, like every other verb
  # ---------------------------------------------------------------------

  def test_create_with_a_here_path_in_a_script
    @engine.parser.run 'create c as can'
    @engine.parser.run 'create c.box as can'
    @engine.parser.run 'create c.s as script : "create ^.box.made as int : 7"'
    @engine.parser.run 'run c.s'
    refute @engine.error?
    assert_equal 7, @engine.heap.root.find_child( 'c' ).find_child( 'box' ).find_child( 'made' ).value
  end

  def test_create_a_direct_child_with_a_here_path
    @engine.parser.run 'create c as can'
    @engine.parser.run 'create c.s as script : "create ^.direct as int : 3"'
    @engine.parser.run 'run c.s'
    refute @engine.error?
    assert_equal 3, @engine.heap.root.find_child( 'c' ).find_child( 'direct' ).value
  end

  def test_create_with_a_two_level_here_path
    @engine.parser.run 'create a as can'
    @engine.parser.run 'create a.c as can'
    @engine.parser.run 'create a.c.s as script : "create ^^.up as int : 2"'
    @engine.parser.run 'run a.c.s'
    refute @engine.error?
    assert_equal 2, @engine.heap.root.find_child( 'a' ).find_child( 'up' ).value
  end

  def test_create_with_a_here_path_in_a_function
    @engine.parser.run 'create a as can'
    @engine.parser.run 'create a.fn as function'
    # the function already has an (empty) on_invoke; create would leave it be
    @engine.parser.run 'put "create ^.made as int : 4" into a.fn.on_invoke'
    @engine.parser.run 'invoke a.fn'
    made = @engine.heap.root.find_child( 'a' ).find_child( 'fn' ).find_child( 'made' )
    assert made, 'expected ^.made to be created under the function'
    assert_equal 4, made.value
  end

  def test_create_with_a_here_path_whose_parent_is_missing_names_it
    @engine.parser.run 'create c as can'
    @engine.parser.run 'create c.s as script : "create ^.nope.x as int : 1"'
    @engine.parser.run 'run c.s'
    assert @engine.error?
    assert_equal "Could not create '^.nope.x': #{Gloo::Core::NotFound.object( 'c.nope' )}",
                 @engine.heap.error.value
  end

  def test_create_with_a_context_path
    @engine.parser.run 'create c as can'
    @engine.parser.run 'context c'
    @engine.parser.run 'create @.x as int : 5'
    refute @engine.error?
    assert_equal 5, @engine.heap.root.find_child( 'c' ).find_child( 'x' ).value
  ensure
    @engine.parser.run 'context root'
  end

  def test_create_with_a_here_path_outside_a_script_is_an_error
    # There's nothing for ^ to be relative to.
    @engine.parser.run 'create ^.y as int : 1'
    assert @engine.error?
    assert_includes @engine.heap.error.value, Gloo::Core::NotFound.object( '^' )
  end

  # ---------------------------------------------------------------------
  #    A computed object path: ( expr )
  # ---------------------------------------------------------------------

  def test_create_at_a_computed_path_with_no_type
    @engine.parser.run 'create list as can'
    @engine.parser.run "create ( 'list.' 'x' )"
    refute @engine.error?
    assert @engine.heap.root.find_child( 'list' ).find_child( 'x' )
  end

  def test_a_value_group_is_not_taken_as_the_name
    @engine.parser.run "create v as string : 'other'"
    @engine.parser.run 'create x as string : ( v )'
    assert @engine.heap.root.find_child( 'x' )
    assert_nil @engine.heap.root.find_child( 'other' )
  end

  # ---------------------------------------------------------------------
  #    The value: the rest of the line, as text
  # ---------------------------------------------------------------------

  def test_a_value_of_several_words_is_kept_whole
    @engine.parser.run 'create s as string : hello world'
    assert_equal 'hello world', value_of( 's' )
    assert_equal 'hello world', @engine.heap.it.value
  end

  def test_spaces_inside_the_value_are_kept
    @engine.parser.run 'create s as string : a  b'
    assert_equal 'a  b', value_of( 's' )
  end

  def test_a_datetime_keeps_its_time
    @engine.parser.run 'create d as datetime : 2026-12-14 10:30'
    assert_equal '2026.12.14 10:30:00 am', value_of( 'd' )
  end

  def test_a_value_that_is_one_quoted_string_loses_its_quotes
    @engine.parser.run "create s as string : 'hello world'"
    assert_equal 'hello world', value_of( 's' )
  end

  # The value is text, so an odd quote in it isn't a mistake.
  def test_a_quote_with_no_partner_is_kept
    [ '"one two', "'one two", 'one two"', '6" pipe', '"', "'", %q("one two') ].each_with_index do |text, i|
      @engine.parser.run "create x#{i} as string : #{text}"
      refute @engine.error?, text
      assert_equal text, @engine.heap.root.children.last.value
    end
  end

  def test_an_odd_parenthesis_in_the_value_is_kept
    [ 'smile :)', 'a ( b', '^[can' ].each_with_index do |text, i|
      @engine.parser.run "create x#{i} as string : #{text}"
      refute @engine.error?, text
      assert_equal text, @engine.heap.root.children.last.value
    end
  end

  def test_a_syntax_problem_before_the_value_is_still_reported
    [ "create ( 'x' as string : one", 'create "x as string : one' ].each do |cmd|
      @engine.heap.error.clear
      @engine.parser.run cmd
      assert @engine.error?, cmd
    end
  end

  def test_an_empty_quoted_value_is_blank
    @engine.parser.run "create x as string : ''"
    assert_equal '', @engine.heap.root.children.last.value
  end

  def test_quotes_inside_a_longer_value_are_kept
    @engine.parser.run "create s as string : 'a' and b"
    assert_equal "'a' and b", value_of( 's' )
  end

  def test_an_expression_is_text
    @engine.parser.run 'create s as string : 1 + 2'
    assert_equal '1 + 2', value_of( 's' )
  end

  def test_an_inline_comment_is_not_part_of_the_value
    @engine.parser.run 'create s as string : hello world # a note'
    assert_equal 'hello world', value_of( 's' )
  end

  def test_a_computed_path_with_a_value_of_several_words
    @engine.parser.run 'create list as can'
    @engine.parser.run "create ( 'list.' 'x' ) as string : two words"
    assert_equal 'two words', @engine.heap.root.find_child( 'list' ).find_child( 'x' ).value
  end

  def test_no_value_after_the_colon_is_the_default
    @engine.parser.run 'create n as int :'
    refute @engine.error?
    assert_equal 0, value_of( 'n' )
  end

  private

  #
  # The value of the top-level object with the given name.
  #
  def value_of( name )
    return @engine.heap.root.find_child( name ).value
  end

end
