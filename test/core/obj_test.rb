require 'test_helper'
require 'tmpdir'

class ObjTest < BaseEngineTest

  def test_obj_creation
    o = Gloo::Core::Obj.new @engine
    assert o
  end

  def test_default_value
    o = Gloo::Core::Obj.new @engine
    assert o
    assert o.value
    assert_equal '', o.value
  end

  def test_obj_not_multiline_value
    o = Gloo::Core::Obj.new @engine
    refute o.multiline_value?
  end

  def test_default_container
    o = Gloo::Core::Obj.new @engine
    assert o
    assert o.children
    assert_equal 0, o.children.count
  end

  def test_setting_value
    o = Gloo::Core::Obj.new @engine
    o.value = 'test'
    assert_equal 'test', o.value
  end

  def test_value_is_string
    o = Gloo::Core::Obj.new @engine
    o.set_value 'test'
    assert o.value_string?
    o.set_value 1
    refute o.value_string?
  end

  def test_value_is_array
    o = Gloo::Core::Obj.new @engine
    o.set_value [ 'test' ]
    assert o.value_is_array?
    o.set_value 1
    refute o.value_is_array?
  end

  def test_value_is_blank
    o = Gloo::Core::Obj.new @engine
    o.set_value ''
    assert o.value_is_blank?
    o.set_value nil
    assert o.value_is_blank?
    o.set_value 'boo'
    refute o.value_is_blank?
  end

  def test_adding_children
    o = Gloo::Core::Obj.new @engine
    assert_equal 0, o.child_count
    s = Gloo::Objs::String.new @engine
    o.add_child s
    assert_equal 1, o.child_count
    assert_equal o, s.parent
  end

  def test_has_child_check
    o = Gloo::Core::Obj.new @engine
    s = Gloo::Objs::String.new @engine
    s.name = 'str'
    o.add_child s
    assert o.contains_child?( 'str' )
    refute o.contains_child?( 'x' )
  end

  def test_find_child
    o = Gloo::Objs::Container.new @engine
    s = Gloo::Objs::String.new @engine
    s.name = 'str'
    refute o.find_child( 'str' )
    o.add_child s
    assert_same s, o.find_child( 'str' )
  end

  def test_delete_children
    o = Gloo::Objs::Container.new @engine
    s = Gloo::Objs::String.new @engine
    s.name = 'one'
    o.add_child s
    assert_equal 1, o.child_count

    s = Gloo::Objs::String.new @engine
    s.name = 'two'
    o.add_child s
    assert_equal 2, o.child_count

    o.delete_children
    assert_equal 0, o.child_count
  end

  def test_remove_child
    o = Gloo::Core::Obj.new @engine
    s = Gloo::Objs::String.new @engine
    s.name = 'str'
    o.add_child s
    assert_equal 1, o.child_count
    o.remove_child s
    assert_equal 0, o.child_count
  end

  def test_find_nonexistant_child
    o = Gloo::Objs::Container.new @engine
    refute o.find_child( 'xtr' )
    s = Gloo::Objs::String.new @engine
    s.name = 'str'
    o.add_child s
    assert_same s, o.find_child( 'str' )
    refute o.find_child( 'xtr' )
    refute o.find_child( 'stri' )
    refute o.find_child( 'st' )
  end

  def test_child_count
    o = Gloo::Core::Obj.new @engine
    assert_equal 0, o.child_count
    o = Gloo::Objs::Container.new @engine
    assert_equal 0, o.child_count
    s = Gloo::Objs::String.new @engine
    s.name = 'str'
    o.add_child s
    assert_equal 1, o.child_count
  end

  def test_type_display
    o = Gloo::Objs::Container.new @engine
    assert_equal 'container', o.type_display
    s = Gloo::Objs::String.new @engine
    assert_equal 'string', s.type_display
  end

  def test_value_display
    s = Gloo::Objs::String.new @engine
    s.value = 'test'
    assert_equal 'test', s.value_display
  end

  def test_messages
    msgs = Gloo::Core::Obj.messages
    assert msgs
    assert msgs.include?( 'unload' )
  end

  def test_can_receive_message
    o = Gloo::Core::Obj.new @engine
    assert o.can_receive_message? 'unload'
    refute o.can_receive_message? 'xyz'
    refute o.can_receive_message? '123'
  end

  def test_sending_message
    o = @engine.factory.create( { :name => 's', :type => 'string' } )
    refute o.send_message( 'xyz' )
    refute o.send_message( 'abc' )
    assert o.send_message( 'unload' )
  end

  def test_dispatch
    o = @engine.factory.create( { :name => 's', :type => 'string' } )
    refute o.dispatch 'xyz'
    refute o.dispatch 'abc'
    assert o.dispatch 'unload'
  end

  def test_doesnt_add_children_on_create
    o = Gloo::Core::Obj.new @engine
    refute o.add_children_on_create?
  end

  def test_is_root_object
    o = @engine.factory.create( { :name => 's', :type => 'string' } )
    refute o.root?
    r = @engine.heap.root
    assert r
    assert r.root?
  end

  #
  # root? used to call name.downcase unconditionally, which raised
  # for any parentless object with a nil name (rather than the
  # default '' from Baseo). Confirm it degrades gracefully instead.
  #
  def test_root_check_does_not_raise_for_nil_name
    o = Gloo::Core::Obj.new @engine
    o.name = nil
    refute o.root?
  end

  #
  # Regression: pn used to return the literal string "root" when
  # called on root itself, which broke path resolution for anything
  # built on top of it (eg. Here.expand_here). Paths are root-relative,
  # so root has no path/name segment of its own.
  #
  def test_root_pn_is_empty
    assert_equal '', @engine.heap.root.pn
  end

  def test_object_can_be_created_by_default
    assert Gloo::Core::Obj.can_create?
  end

  def test_getting_pn_for_obj
    o = @engine.parser.parse_immediate "create can as can"
    o.run
    j = @engine.heap.root.children.first
    assert_equal 'can', j.pn

    o = @engine.parser.parse_immediate "create can.one as can"
    o.run
    j = j.children.first
    assert_equal 'can.one', j.pn

    o = @engine.parser.parse_immediate "create can.one.two as can"
    o.run
    j = j.children.first
    assert_equal 'can.one.two', j.pn
  end

  def test_display_value
    @engine.parser.run "create can as can"
    j = @engine.heap.root.children.first
    assert_equal 'can', j.display_value
  end

  def test_find_add_child
    o = Gloo::Objs::Container.new @engine
    assert 0, o.child_count
    child = o.find_add_child( 's', 'string' )
    assert child
    assert 1, o.child_count

    c2 = o.find_add_child( 's', 'string' )
    assert c2
    assert 1, o.child_count
    assert_same child, c2
  end

  def test_telling_an_object_to_unload
    @engine.parser.run 'load test'
    @engine.parser.run 'files'
    assert_equal 1, @engine.heap.it.value
    assert_equal 1, @engine.heap.root.child_count

    @engine.parser.run 'tell test to unload'

    @engine.parser.run 'files'
    assert_equal 0, @engine.heap.it.value
    assert_equal 0, @engine.heap.root.child_count
  end

  def test_telling_an_object_to_save
    original = File.read( fixture_path )

    @engine.parser.run 'load test'
    @engine.parser.run "put 'msg via obj test' into test.msg"
    o = @engine.heap.root.children.first
    o.send_message( 'save' )
    refute @engine.error?

    assert_includes File.read( fixture_path ), 'msg via obj test'
  ensure
    File.write( fixture_path, original ) if original
  end

  def test_cannot_save_the_root_object
    @engine.heap.root.send_message( 'save' )
    assert @engine.error?
  end

  def test_cannot_unload_the_root_object
    @engine.heap.root.send_message( 'unload' )
    assert @engine.error?
  end

  def test_cannot_reload_the_root_object
    @engine.heap.root.send_message( 'reload' )
    assert @engine.error?
  end

  def test_unloading_a_child_leaves_the_file_and_its_root
    @engine.parser.run 'load test'
    test_obj = @engine.heap.root.find_child( 'test' )
    assert test_obj.find_child( 'msg' )

    test_obj.find_child( 'msg' ).send_message( 'unload' )

    refute test_obj.find_child( 'msg' ), 'the child should be gone'
    assert @engine.heap.root.find_child( 'test' ), 'the root should still be loaded'
    assert_equal 1, @engine.persist_man.maps.count, 'the file mapping should be untouched'
  end

  def fixture_path
    File.join( default_user_root, 'projects', 'test.gloo' )
  end

  def test_telling_an_object_to_reload
    @engine.parser.run 'load test'
    @engine.parser.run 'files'
    assert_equal 1, @engine.heap.it.value
    assert_equal 1, @engine.heap.root.child_count

    @engine.parser.run 'tell test to reload'

    @engine.parser.run 'files'
    assert_equal 1, @engine.heap.it.value
    assert_equal 1, @engine.heap.root.child_count
  end

  def test_obj_is_alias_check
    o = Gloo::Objs::Container.new @engine
    assert o
    refute o.is_alias?

    o = Gloo::Objs::String.new @engine
    assert o
    refute o.is_alias?

    o = Gloo::Objs::Alias.new @engine
    assert o
    assert o.is_alias?
  end

  def test_obj_is_function_check
    o = Gloo::Objs::Container.new @engine
    assert o
    refute o.is_function?

    o = Gloo::Objs::String.new @engine
    assert o
    refute o.is_function?

    o = Gloo::Objs::Function.new @engine
    assert o
    assert o.is_function?
  end

  def test_check_for_blank
    o = @engine.parser.parse_immediate 'create s as string'
    o.run
    assert_equal 1, @engine.heap.root.child_count
    o = @engine.parser.parse_immediate 'check s for blank?'
    o.run
    assert @engine.heap.it.value

    o = @engine.parser.parse_immediate "put 'x' into s"
    o.run

    o = @engine.parser.parse_immediate 'check s for blank?'
    o.run
    refute @engine.heap.it.value
  end

  def test_check_for_contains
    o = @engine.parser.parse_immediate 'create c as can'
    o.run
    assert_equal 1, @engine.heap.root.child_count
    o = @engine.parser.parse_immediate 'check c for contains?'
    o.run
    refute @engine.heap.it.value

    o = @engine.parser.parse_immediate "create c.a as string"
    o.run

    o = @engine.parser.parse_immediate 'check c for contains?'
    o.run
    assert @engine.heap.it.value
  end

  def test_find_child_resolve_alias
    @engine.parser.run 'create s as string : hello'
    @engine.parser.run 'create a as alias : s'
    can = @engine.heap.root
    a = can.find_child( 'a' )
    resolved = can.find_child_resolve_alias( 'a' )
    assert resolved
    refute_same a, resolved
    assert_equal 'hello', resolved.value
  end

  def test_find_child_value
    @engine.parser.run 'create s as string : world'
    can = @engine.heap.root
    val = can.find_child_value( 's' )
    assert_equal 'world', val
    assert_nil can.find_child_value( 'nonexistent' )
  end

  def test_responds_to_message
    @engine.parser.run 'create s as string : test'
    @engine.parser.run "check s for responds_to? 'blank?'"
    assert @engine.heap.it.value

    @engine.parser.run "check s for responds_to? 'nosuchmsg'"
    refute @engine.heap.it.value
  end

  # -------------------------------------------------------------------
  #   #doc
  # -------------------------------------------------------------------

  def test_default_doc_is_blank
    o = Gloo::Core::Obj.new @engine
    assert_equal '', o.doc
  end

  def test_doc_responds_to_message
    @engine.parser.run 'create s as string : test'
    assert @engine.heap.root.find_child( 's' ).can_receive_message?( 'doc' )
  end

  def test_check_for_doc_puts_the_cleaned_string_into_it
    @engine.parser.run 'create s as string : test'
    s = @engine.heap.root.find_child( 's' )
    s.doc = 'The thing that s is for.'

    @engine.parser.run 'check s for doc'
    assert_equal 'The thing that s is for.', @engine.heap.it.value
  end

  def test_check_for_doc_with_no_doc_puts_a_blank_string_into_it
    @engine.parser.run 'create s as string : test'
    @engine.parser.run 'check s for doc'
    assert_equal '', @engine.heap.it.value
  end

  def test_tell_to_doc_also_works
    @engine.parser.run 'create s as string : test'
    @engine.heap.root.find_child( 's' ).doc = 'Told, not checked.'

    @engine.parser.run 'tell s to doc'
    assert_equal 'Told, not checked.', @engine.heap.it.value
  end

  def test_a_listed_message_with_no_implementation_sets_it_false
    o = Gloo::Objs::String.new( @engine )
    @engine.heap.it.set_to 'stale'
    assert_equal false, o.dispatch( 'ghost' )
    assert @engine.error?
    assert_includes @engine.heap.error.value, 'Message ghost not implemented'
    assert_equal false, @engine.heap.it.value
  end

  # -------------------------------------------------------------------
  #   source_dir / source_file: where an object was loaded from
  # -------------------------------------------------------------------

  def test_source_messages_are_on_every_object
    @engine.parser.run 'create s as string : test'
    s = @engine.heap.root.find_child( 's' )
    assert s.can_receive_message?( 'source_dir' )
    assert s.can_receive_message?( 'source_file' )
  end

  def test_source_file_of_a_root_object
    with_source_files( 'alpha.gloo' => "alpha [can] :\n  s [string] : a\n" ) do |dir|
      @engine.parser.run 'load alpha'
      @engine.parser.run 'check alpha for source_file'
      refute @engine.error?
      assert_equal File.join( dir, 'alpha.gloo' ), @engine.heap.it.value
    end
  end

  def test_source_dir_of_a_root_object_has_no_trailing_slash
    with_source_files( 'alpha.gloo' => "alpha [can] :\n  s [string] : a\n" ) do |dir|
      @engine.parser.run 'load alpha'
      @engine.parser.run 'check alpha for source_dir'
      refute @engine.error?
      assert_equal dir.chomp( '/' ), @engine.heap.it.value
    end
  end

  def test_source_file_of_a_nested_object
    with_source_files( 'alpha.gloo' => "alpha [can] :\n  inner [can] :\n    s [string] : a\n" ) do |dir|
      @engine.parser.run 'load alpha'
      @engine.parser.run 'check alpha.inner.s for source_file'
      assert_equal File.join( dir, 'alpha.gloo' ), @engine.heap.it.value
    end
  end

  def test_source_file_of_an_object_in_a_subfolder
    with_source_files( 'sub/beta.gloo' => "beta [can] :\n  s [string] : b\n" ) do |dir|
      @engine.parser.run 'load sub/beta'
      @engine.parser.run 'check beta.s for source_dir'
      assert_equal File.join( dir, 'sub' ), @engine.heap.it.value
    end
  end

  def test_source_file_of_a_runtime_child_of_a_loaded_object
    # Created after loading, so no file declares it: it answers with the
    # file of the nearest object that was declared in one.
    with_source_files( 'alpha.gloo' => "alpha [can] :\n  s [string] : a\n" ) do |dir|
      @engine.parser.run 'load alpha'
      @engine.parser.run 'create alpha.added as string : later'
      @engine.parser.run 'check alpha.added for source_file'
      assert_equal File.join( dir, 'alpha.gloo' ), @engine.heap.it.value
    end
  end

  def test_source_file_of_an_object_not_from_a_file_is_blank
    @engine.parser.run 'create s as string : test'
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'check s for source_file'
    refute @engine.error?
    assert_equal '', @engine.heap.it.value

    @engine.parser.run 'check s for source_dir'
    refute @engine.error?
    assert_equal '', @engine.heap.it.value
  end

  def test_source_file_in_a_namespace_split_across_files
    files = {
      'one.gloo' => "ns [can] :\n  a [string] : from one\n",
      'two.gloo' => "ns [can] :\n  b [string] : from two\n"
    }
    with_source_files( files ) do |dir|
      @engine.parser.run 'load one'
      @engine.parser.run 'load two'

      @engine.parser.run 'check ns.a for source_file'
      assert_equal File.join( dir, 'one.gloo' ), @engine.heap.it.value
      @engine.parser.run 'check ns.b for source_file'
      assert_equal File.join( dir, 'two.gloo' ), @engine.heap.it.value

      # Declared in both: the first file loaded answers.
      @engine.parser.run 'check ns for source_file'
      assert_equal File.join( dir, 'one.gloo' ), @engine.heap.it.value
    end
  end

  def test_source_file_with_nested_container_shorthand
    files = {
      'one.gloo' => "ns.first [can] :\n  a [string] : from one\n",
      'two.gloo' => "ns.second [can] :\n  b [string] : from two\n"
    }
    with_source_files( files ) do |dir|
      @engine.parser.run 'load one'
      @engine.parser.run 'load two'

      @engine.parser.run 'check ns.second for source_file'
      assert_equal File.join( dir, 'two.gloo' ), @engine.heap.it.value
      @engine.parser.run 'check ns.second.b for source_file'
      assert_equal File.join( dir, 'two.gloo' ), @engine.heap.it.value
      @engine.parser.run 'check ns for source_file'
      assert_equal File.join( dir, 'one.gloo' ), @engine.heap.it.value
    end
  end

  def test_source_file_of_a_file_object_is_where_it_was_declared
    # Not the path the file object holds.
    with_source_files( 'alpha.gloo' => "alpha [can] :\n  f [file] : /some/other/place.txt\n" ) do |dir|
      @engine.parser.run 'load alpha'
      @engine.parser.run 'check alpha.f for source_file'
      assert_equal File.join( dir, 'alpha.gloo' ), @engine.heap.it.value
    end
  end

  def test_source_file_after_unload_is_blank
    with_source_files( 'alpha.gloo' => "alpha [can] :\n  s [string] : a\n" ) do
      @engine.parser.run 'load alpha'
      alpha = @engine.heap.root.find_child( 'alpha' )
      @engine.parser.run 'tell alpha to unload'
      alpha.send_message( 'source_file' )
      assert_equal '', @engine.heap.it.value
    end
  end

  # A string object that has been sent a message with these params.
  def obj_with_params( params )
    @engine.parser.run 'create s as string'
    o = @engine.heap.root.find_child( 's' )
    o.instance_variable_set( :@params, Gloo::Core::Tokens.new( params ) )
    return o
  end

  def test_param_groups_one_per_token
    o = obj_with_params( "'a' b 3" )
    assert_equal [ [ "'a'" ], [ 'b' ], [ '3' ] ], o.param_groups
  end

  def test_param_groups_a_group_is_one_param
    o = obj_with_params( "( 'a' + 'b' ) (x) 'y'" )
    assert_equal [ [ '(', "'a'", '+', "'b'", ')' ], [ '(', 'x', ')' ], [ "'y'" ] ], o.param_groups
  end

  def test_param_groups_nested
    o = obj_with_params( '( 1 * ( 2 + 3 ) ) 4' )
    assert_equal 2, o.param_groups.length
    assert_equal [ '4' ], o.param_groups.last
  end

  def test_param_groups_none
    o = obj_with_params( '' )
    assert_equal [], o.param_groups
  end

  def test_param_value
    o = obj_with_params( "( 2 * ( 3 + 4 ) ) 'x'" )
    assert_equal [ 14, true ], o.param_value( 0 )
    assert_equal [ 'x', true ], o.param_value( 1 )
  end

  def test_param_value_that_fails
    o = obj_with_params( 'no.such' )
    _value, ok = o.param_value( 0 )
    refute ok
    assert_equal false, @engine.heap.it.value
  end

  def test_param_path
    @engine.parser.run 'create n as int : 2'
    o = obj_with_params( "a.b ( 'list.' n )" )
    assert_equal 'a.b', o.param_path( 0 )
    assert_equal 'list.2', o.param_path( 1 )
  end

  def test_params_given
    o = obj_with_params( "'a'" )
    assert o.params_given?( 1 )
    refute o.params_given?( 2 )
    assert_equal Gloo::Core::Obj::MISSING_PARAM_ERR, @engine.heap.error.value
  end

  def test_responds_to_with_a_missing_object_is_reported
    @engine.parser.parse_immediate( "create s as string : 'hello'" ).run
    assert_missing_param_reported 's', 'responds_to?'
  end

  private

  #
  # Write the given files (relative path => content) into a scratch
  # project folder, point the project path at it, and yield the folder.
  #
  def with_source_files( files )
    dir = Dir.mktmpdir
    files.each do |name, content|
      path = File.join( dir, name )
      FileUtils.mkdir_p( File.dirname( path ) )
      File.write( path, content )
    end
    @engine.settings.override_project_path( "#{dir}/" )
    yield dir
  ensure
    FileUtils.remove_entry dir if dir
  end
end
