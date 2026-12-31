require 'test_helper'
require 'tempfile'
require 'digest'

class FileHandleTest < BaseEngineTest

  def test_the_typename
    assert_equal 'file', Gloo::Objs::FileHandle.typename
  end

  def test_the_short_typename
    assert_equal 'dir', Gloo::Objs::FileHandle.short_typename
  end

  def test_doc_data
    data = Gloo::Objs::FileHandle.doc_data
    assert_equal Gloo::Objs::FileHandle.typename, data[:name]
    assert_equal Gloo::Objs::FileHandle.short_typename, data[:shortcut]
  end

  def test_find_type
    assert @dic.find_obj( 'file' )
    assert @dic.find_obj( 'FILE' )
    assert @dic.find_obj( 'dir' )
  end

  def test_messages
    msgs = Gloo::Objs::FileHandle.messages
    assert msgs
    assert msgs.include?( 'read' )
    assert msgs.include?( 'write' )
    assert msgs.include?( 'append' )
    assert msgs.include?( 'page' )
    assert msgs.include?( 'show' )
    assert msgs.include?( 'open' )
    assert msgs.include?( 'find_match' )
    assert msgs.include?( 'exists?' )
    assert msgs.include?( 'is_file?' )
    assert msgs.include?( 'is_dir?' )
    assert msgs.include?( 'get_sha256' )
  end

  def test_append_to_file_without_trailing_newline
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.write( 'existing content' )
    tmp.close

    i = @engine.parser.parse_immediate "create f as file : '#{tmp.path}'"
    i.run
    i = @engine.parser.parse_immediate "tell f to append 'new line'"
    i.run

    result = File.read( tmp.path )
    assert result.include?( "existing content" )
    assert result.include?( "new line" )
    # new line should be on its own line
    assert_match( /existing content\nnew line/, result )
  ensure
    tmp.unlink
  end

  # write saves exactly what it's given; append adds whole lines.
  def test_write_adds_no_newline_and_append_does
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.close
    @engine.parser.run "create f as file : #{tmp.path}"
    @engine.parser.run "tell f to write 'one'"
    assert_equal 'one', File.read( tmp.path )
    @engine.parser.run "tell f to append 'two'"
    assert_equal "one\ntwo\n", File.read( tmp.path )
    @engine.parser.run "tell f to append 'three'"
    assert_equal "one\ntwo\nthree\n", File.read( tmp.path )
    @engine.parser.run "tell f to write 'four'"
    assert_equal 'four', File.read( tmp.path )
  ensure
    tmp.unlink
  end

  def test_append_does_not_double_a_newline
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.close
    @engine.parser.run "create f as file : #{tmp.path}"
    @engine.parser.run 'create t as text'
    @engine.heap.root.find_child( 't' ).set_value "one\n"
    @engine.parser.run 'tell f to append t'
    assert_equal "one\n", File.read( tmp.path )
  ensure
    tmp.unlink
  end

  def test_append_to_file_with_trailing_newline
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.write( "existing content\n" )
    tmp.close

    i = @engine.parser.parse_immediate "create f as file : '#{tmp.path}'"
    i.run
    i = @engine.parser.parse_immediate "tell f to append 'new line'"
    i.run

    result = File.read( tmp.path )
    assert_match( /existing content\nnew line/, result )
    # no blank line between items
    refute_match( /existing content\n\nnew line/, result )
  ensure
    tmp.unlink
  end

  def test_adds_children_on_create
    o = Gloo::Objs::FileHandle.new( @engine )
    refute o.add_children_on_create?
  end

  def test_getting_file_name_when_blank
    i = @engine.parser.parse_immediate "create f as file"
    i.run
    obj = @engine.heap.root.children.first
    assert obj

    i = @engine.parser.parse_immediate 'check f for get_name'
    i.run
    assert_equal '', @engine.heap.it.value
  end

  def test_getting_file_ext_when_blank
    i = @engine.parser.parse_immediate "create f as file"
    i.run
    obj = @engine.heap.root.children.first
    assert obj

    i = @engine.parser.parse_immediate 'check f for get_ext'
    i.run
    assert_equal '', @engine.heap.it.value
  end

  def test_getting_file_parent_when_blank
    i = @engine.parser.parse_immediate "create f as file"
    i.run
    obj = @engine.heap.root.children.first
    assert obj

    i = @engine.parser.parse_immediate 'check f for get_parent'
    i.run
    assert_equal '', @engine.heap.it.value
  end

  def test_getting_file_name
    f = "/path/to/file.txt"
    i = @engine.parser.parse_immediate "create f as file : '#{f}'"
    i.run
    obj = @engine.heap.root.children.first
    assert obj
    assert_equal f, obj.value

    i = @engine.parser.parse_immediate 'check f for get_name'
    i.run
    assert_equal 'file', @engine.heap.it.value
  end

  def test_getting_file_ext
    f = "/path/to/file.txt"
    i = @engine.parser.parse_immediate "create f as file : '#{f}'"
    i.run
    obj = @engine.heap.root.children.first
    assert obj
    assert_equal f, obj.value

    i = @engine.parser.parse_immediate 'check f for get_ext'
    i.run
    assert_equal '.txt', @engine.heap.it.value
  end

  def test_getting_file_parent
    f = "/path/to/file.txt"
    i = @engine.parser.parse_immediate "create f as file : '#{f}'"
    i.run
    obj = @engine.heap.root.children.first
    assert obj
    assert_equal f, obj.value

    i = @engine.parser.parse_immediate 'check f for get_parent'
    i.run
    assert_equal '/path/to', @engine.heap.it.value
  end

  def test_write_and_read
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.close

    i = @engine.parser.parse_immediate "create f as file : '#{tmp.path}'"
    i.run
    i = @engine.parser.parse_immediate "tell f to write 'hello world'"
    i.run

    assert_equal 'hello world', File.read( tmp.path )

    i = @engine.parser.parse_immediate 'tell f to read'
    i.run
    assert_equal 'hello world', @engine.heap.it.value
  ensure
    tmp.unlink
  end

  def test_exists_msg
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.close

    i = @engine.parser.parse_immediate "create f as file : '#{tmp.path}'"
    i.run
    i = @engine.parser.parse_immediate 'check f for exists?'
    i.run
    assert @engine.heap.it.value

    tmp.unlink
    i = @engine.parser.parse_immediate 'check f for exists?'
    i.run
    refute @engine.heap.it.value
  end

  def test_read_into_missing_object_is_an_error
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.write( 'content' )
    tmp.close

    @engine.parser.run "create f as file : '#{tmp.path}'"
    @engine.parser.run 'tell f to read no.such.obj'
    assert @engine.error?
    assert_equal Gloo::Core::NotFound.object( 'no.such.obj' ),
      @engine.heap.error.value
  ensure
    tmp.unlink
  end

  def test_file_system_failures_are_errors
    require 'tmpdir'
    Dir.mktmpdir do |dir|
      missing = File.join( dir, 'no', 'such', 'x.txt' )
      @engine.parser.run "create w as file : '#{missing}'"
      @engine.parser.run "tell w to write 'hi'"
      assert_equal Gloo::Core::NotFound.file( missing ), @engine.heap.error.value

      @engine.heap.error.clear
      @engine.parser.run 'tell w to delete'
      assert_equal Gloo::Core::NotFound.file( missing ), @engine.heap.error.value

      @engine.heap.error.clear
      @engine.parser.run "create d as file : '#{dir}'"
      @engine.parser.run 'tell d to read'
      assert @engine.heap.error.value.start_with?( "Could not read '#{dir}'" )
      assert_equal Gloo::Core::Error::RUNTIME, @engine.heap.error.kind
    end
  end

  def test_read_missing_file_sets_it_false
    @engine.parser.run "create f as file : '/tmp/gloo_no_such_file_xyz'"
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell f to read'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_read_into_missing_object_sets_it_false
    @engine.parser.run "create f as file : '/etc/hosts'"
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell f to read no.such.obj'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_read_into_an_object_sets_it_true
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.write( 'hello' )
    tmp.close

    @engine.parser.run "create f as file : '#{tmp.path}'"
    @engine.parser.run 'create s as string'
    @engine.parser.run 'tell f to read s'
    refute @engine.error?
    assert_equal 'hello', @engine.heap.root.find_child( 's' ).value
    assert_equal true, @engine.heap.it.value
  ensure
    tmp.unlink
  end

  def test_read_into_an_object_from_a_missing_file_sets_it_false
    @engine.parser.run "create f as file : '/tmp/gloo_no_such_file_xyz'"
    @engine.parser.run 'create s as string : unchanged'
    @engine.parser.run 'tell f to read s'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
    assert_equal 'unchanged', @engine.heap.root.find_child( 's' ).value
  end

  def test_get_sha256_missing_file_sets_it_false
    @engine.parser.run "create f as file : '/tmp/gloo_no_such_file_xyz'"
    @engine.heap.it.set_to 'before'
    @engine.parser.run 'tell f to get_sha256'
    assert @engine.error?
    assert_equal false, @engine.heap.it.value
  end

  def test_show_of_a_missing_file_is_an_error
    @engine.heap.it.set_to 'before'
    @engine.parser.run "create f as file : '/tmp/gloo_no_such_file_xyz'"
    @engine.parser.run 'tell f to show'
    assert @engine.error?
    assert_includes @engine.heap.error.value.to_s, "File '/tmp/gloo_no_such_file_xyz' was not found."
  end

  def test_show_of_a_folder_is_an_error
    @engine.heap.it.set_to 'before'
    @engine.parser.run "create f as file : '/tmp'"
    @engine.parser.run 'tell f to show'
    assert @engine.error?
    assert_includes @engine.heap.error.value.to_s, "'/tmp' is a folder, not a file."
  end

  def test_page_of_a_missing_file_is_an_error
    @engine.heap.it.set_to 'before'
    @engine.parser.run "create f as file : '/tmp/gloo_no_such_file_xyz'"
    @engine.parser.run 'tell f to page'
    assert @engine.error?
    assert_includes @engine.heap.error.value.to_s, "File '/tmp/gloo_no_such_file_xyz' was not found."
  end

  def test_a_missing_object_as_the_param_leaves_the_file_alone
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    tmp.write( 'existing content' )
    tmp.close

    @engine.parser.parse_immediate( "create f as file : '#{tmp.path}'" ).run
    assert_missing_param_reported 'f', 'write', 'append'
    assert_equal 'existing content', File.read( tmp.path )
  ensure
    tmp.unlink
  end

  #
  # Run the block as if the terminal's settings weren't UTF-8 (no LANG),
  # with a file object, f, for a scratch file holding the bytes.
  #
  def with_no_locale( bytes )
    was = Encoding.default_external
    verbose = $VERBOSE
    $VERBOSE = nil
    tmp = Tempfile.new( [ 'gloo_test', '.txt' ] )
    File.binwrite( tmp.path, bytes )
    @engine.parser.run "create f as file : '#{tmp.path}'"
    Encoding.default_external = Encoding::US_ASCII
    yield tmp.path
  ensure
    Encoding.default_external = was
    $VERBOSE = verbose
    tmp&.close!
  end

  def test_text_is_utf8_whatever_the_locale
    with_no_locale( 'café 🎉' ) do
      @engine.parser.run 'tell f to read'
      assert_equal 'café 🎉', @engine.heap.it.value
      assert_equal 6, @engine.heap.it.value.size

      @engine.parser.run "create s as string"
      @engine.parser.run 'tell f to read s'
      @engine.parser.run "put s and ' — ok' into s"
      refute @engine.error?
      assert_equal 'café 🎉 — ok', @engine.heap.root.find_child( 's' ).value
    end
  end

  def test_write_and_append_keep_the_text_whatever_the_locale
    with_no_locale( "é\n" ) do |path|
      @engine.parser.run "tell f to append 'ü'"
      assert_equal "é\nü\n".b, File.binread( path )
      @engine.parser.run "tell f to write 'naïve'"
      assert_equal 'naïve'.b, File.binread( path )
    end
  end

  def test_show_is_utf8_whatever_the_locale
    with_no_locale( 'café' ) do
      out, = capture_io { @engine.parser.run 'tell f to show' }
      assert_equal "café\n", out
    end
  end

  def test_bytes_that_arent_utf8_are_replaced_with_a_warning
    with_no_locale( "caf\xE9 ok".b ) do |path|
      warnings = capture_warnings { @engine.parser.run 'tell f to read' }
      assert_equal "caf\uFFFD ok", @engine.heap.it.value
      assert_equal 1, warnings.size
      assert_includes warnings.first, path
      assert_includes warnings.first, 'not valid UTF-8'
      # Its hash is of the bytes as they are.
      assert_equal Digest::SHA256.hexdigest( "caf\xE9 ok".b ), Gloo::Objs::FileHandle.hash_for_file( path )
    end
  end

end
