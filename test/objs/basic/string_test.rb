require 'test_helper'

class StringTest < BaseEngineTest

  def test_the_typename
    assert_equal 'string', Gloo::Objs::String.typename
  end

  def test_the_short_typename
    assert_equal 'str', Gloo::Objs::String.short_typename
  end

  def test_doc_data
    data = Gloo::Objs::String.doc_data
    assert_equal Gloo::Objs::String.typename, data[:name]
    assert_equal Gloo::Objs::String.short_typename, data[:shortcut]
  end

  def test_find_type
    assert @dic.find_obj( 'string' )
    assert @dic.find_obj( 'string' )
    assert @dic.find_obj( 'str' )
    assert @dic.find_obj( 'str' )
  end

  def test_setting_the_value
    o = Gloo::Objs::String.new @engine
    o.set_value( 'a string' )
    assert_equal 'a string', o.value
    o.set_value( 3 )
    assert_equal '3', o.value
    o.set_value( '177' )
    assert_equal '177', o.value
    o.set_value( ' 1 ' )
    assert_equal ' 1 ', o.value
    o.set_value( -13 )
    assert_equal '-13', o.value
  end

  def test_messages
    msgs = Gloo::Objs::String.messages
    assert msgs
    assert msgs.include?( 'starts_with?' )
    assert msgs.include?( 'ends_with?' )
    assert msgs.include?( 'substring?' )
    assert msgs.include?( 'index_of' )

    assert msgs.include?( 'up' )
    assert msgs.include?( 'down' )
    assert msgs.include?( 'unload' )

    assert msgs.include?( 'gen_alphanumeric' )
    assert msgs.include?( 'gen_uuid' )
    assert msgs.include?( 'gen_hex' )
    assert msgs.include?( 'gen_base64' )

    assert msgs.include?( 'encode64' )
    assert msgs.include?( 'decode64' )

    assert msgs.include?( 'split' )
    assert msgs.include?( 'splitl' )
    assert msgs.include?( 'splitr' )
    assert msgs.include?( 'split_list' )
    assert msgs.include?( 'word_wrap' )
  end

  def test_size_msg
    o = Gloo::Objs::String.new @engine
    o.set_value 'one'
    assert_equal 3, o.msg_size
  end

  def test_starts_with_msg
    o = @engine.parser.parse_immediate 'create s as string : "abc"'
    o.run
    assert_equal 1, @engine.heap.root.child_count
    s = @engine.heap.root.children.first
    assert_equal 'abc', s.value

    o = @engine.parser.parse_immediate "check s for starts_with? 'a'"
    o.run
    assert @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for starts_with? 'ab'"
    o.run
    assert @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for starts_with? 'abc'"
    o.run
    assert @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for starts_with? 'x'"
    o.run
    refute @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for starts_with? 'abcd'"
    o.run
    refute @engine.heap.it.value
  end

  def test_ends_with_msg
    o = @engine.parser.parse_immediate 'create s as string : "abc"'
    o.run
    assert_equal 1, @engine.heap.root.child_count
    s = @engine.heap.root.children.first
    assert_equal 'abc', s.value

    o = @engine.parser.parse_immediate "check s for ends_with? 'c'"
    o.run
    assert @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for ends_with? 'abc'"
    o.run
    assert @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for ends_with? 'abcd'"
    o.run
    refute @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for ends_with? 'b'"
    o.run
    refute @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for ends_with? 'bc'"
    o.run
    assert @engine.heap.it.value
  end

  def test_contains_msg
    o = @engine.parser.parse_immediate 'create s as string : "abc"'
    o.run
    assert_equal 1, @engine.heap.root.child_count
    s = @engine.heap.root.children.first
    assert_equal 'abc', s.value

    o = @engine.parser.parse_immediate "check s for substring? 'bc'"
    o.run
    assert @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for substring? 'abcd'"
    o.run
    refute @engine.heap.it.value
  end

  def test_up_msg
    o = Gloo::Objs::String.new @engine
    o.set_value 'test'
    assert_equal 'TEST', o.msg_up
    assert_equal 'TEST', @engine.heap.it.value
  end

  def test_down_msg
    o = Gloo::Objs::String.new @engine
    o.set_value 'test'
    assert_equal 'test', o.msg_down
    assert_equal 'test', @engine.heap.it.value
  end

  def test_word_wrap_msg_default_width_is_terminal_width
    pin_screen_cols
    o = Gloo::Objs::String.new @engine
    o.set_value( ( 'word ' * 30 ).strip )
    result = o.msg_word_wrap
    assert_equal result, o.value
    assert_equal result, @engine.heap.it.value
    assert result.split( "\n" ).count > 1, result
    result.split( "\n" ).each do |line|
      assert line.length <= Gloo::App::Settings.cols( @engine )
    end
  end

  def test_word_wrap_msg_with_explicit_width
    o = @engine.parser.parse_immediate 'create s as string : "one two three four five"'
    o.run
    o = @engine.parser.parse_immediate 'check s for word_wrap 10'
    o.run

    wrapped = @engine.heap.it.value
    assert_equal wrapped, @engine.heap.root.children.first.value
    wrapped.split( "\n" ).each do |line|
      assert line.length <= 10
    end
  end

  def test_word_wrap_msg_does_not_break_a_long_word
    o = @engine.parser.parse_immediate(
      'create s as string : "http://example.com/a-really-long-url short"' )
    o.run
    o = @engine.parser.parse_immediate 'check s for word_wrap 10'
    o.run

    assert_includes @engine.heap.it.value.split( "\n" ), 'http://example.com/a-really-long-url'
  end

  def test_page_msg
    o = Gloo::Objs::String.new @engine
    o.set_value 'test'
    out, _err = capture_io do
      o.msg_page
    end
    assert_match 'test', out
  end

  def test_string_encoding_base64
    orig_value = 'Many hands make light work.'
    o = Gloo::Objs::String.new @engine
    o.set_value orig_value
    assert_equal orig_value, o.value

    o.msg_encode64
    refute_equal orig_value, o.value

    o.msg_decode64
    assert_equal orig_value, o.value
  end

  def test_string_url_escape
    orig_value = 'http://my.site.come/this is \a test?name=John Doe'
    o = Gloo::Objs::String.new @engine
    o.set_value orig_value
    assert_equal orig_value, o.value

    o.msg_escape
    refute_equal orig_value, o.value
    
    o.msg_unescape
    assert_equal orig_value, o.value
  end

  # escape is for a whole URL, so what separates its parts is kept.
  def test_escape_keeps_the_characters_with_a_job_in_a_url
    o = Gloo::Objs::String.new @engine
    o.set_value 'http://a.com/b c?d=e f&g=h+i'
    o.msg_escape
    assert_equal 'http://a.com/b%20c?d=e%20f&g=h+i', o.value
  end

  def test_trim_msg
    o = Gloo::Objs::String.new @engine
    o.set_value '  hello  '
    assert_equal 'hello', o.msg_trim
    assert_equal 'hello', o.value
    assert_equal 'hello', @engine.heap.it.value
  end

  def test_sub_msg
    o = @engine.parser.parse_immediate 'create s as string : "hello world"'
    o.run
    s = @engine.heap.root.children.first
    o = @engine.parser.parse_immediate "check s for sub 'world' 'gloo'"
    o.run
    assert_equal 'hello gloo', @engine.heap.it.value
  end

  def test_gsub_msg
    o = @engine.parser.parse_immediate 'create s as string : "aabbaa"'
    o.run
    s = @engine.heap.root.children.first
    o = @engine.parser.parse_immediate "check s for gsub 'a' 'x'"
    o.run
    assert_equal 'xxbbxx', @engine.heap.it.value
  end

  def test_split_msg
    o = @engine.parser.parse_immediate 'create s as string : "one two three"'
    o.run
    s = @engine.heap.root.children.first
    o = @engine.parser.parse_immediate "check s for split 4 7"
    o.run
    assert_equal 'two', @engine.heap.it.value
    assert_equal 'one two three', s.value
  end

  def test_split_msg_clamps_out_of_range_indexes
    o = @engine.parser.parse_immediate 'create s as string : "one two three"'
    o.run
    s = @engine.heap.root.children.first

    o = @engine.parser.parse_immediate "check s for split -5 4"
    o.run
    assert_equal 'one ', @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for split 8 100"
    o.run
    assert_equal 'three', @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for split 9 4"
    o.run
    assert_equal '', @engine.heap.it.value
  end

  def test_index_of_msg_found
    o = @engine.parser.parse_immediate 'create s as string : "one two three two"'
    o.run
    s = @engine.heap.root.children.first
    o = @engine.parser.parse_immediate "check s for index_of 'two'"
    o.run
    assert_equal 4, @engine.heap.it.value
    assert_equal 'one two three two', s.value

    o = @engine.parser.parse_immediate "check s for index_of 'one'"
    o.run
    assert_equal 0, @engine.heap.it.value
  end

  def test_index_of_msg_not_found
    o = @engine.parser.parse_immediate 'create s as string : "one two three"'
    o.run
    o = @engine.parser.parse_immediate "check s for index_of 'four'"
    o.run
    assert_equal( -1, @engine.heap.it.value )
  end

  def test_index_of_msg_with_from
    o = @engine.parser.parse_immediate 'create s as string : "one two three two"'
    o.run

    o = @engine.parser.parse_immediate "check s for index_of 'two' 5"
    o.run
    assert_equal 14, @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for index_of 'two' 4"
    o.run
    assert_equal 4, @engine.heap.it.value

    o = @engine.parser.parse_immediate "check s for index_of 'two' 15"
    o.run
    assert_equal( -1, @engine.heap.it.value )

    o = @engine.parser.parse_immediate "check s for index_of 'two' 17"
    o.run
    assert_equal( -1, @engine.heap.it.value )
  end

  def test_index_of_msg_from_out_of_range
    o = @engine.parser.parse_immediate 'create s as string : "one two three"'
    o.run

    o = @engine.parser.parse_immediate "check s for index_of 'two' 100"
    o.run
    assert_equal false, @engine.heap.it.value
    assert @engine.error?

    @engine.heap.error.clear
    o = @engine.parser.parse_immediate "check s for index_of 'one' -3"
    o.run
    assert_equal false, @engine.heap.it.value
    assert @engine.error?
  end

  def test_index_of_msg_missing_param
    o = @engine.parser.parse_immediate 'create s as string : "one two three"'
    o.run
    o = @engine.parser.parse_immediate "check s for index_of"
    o.run
    assert_equal false, @engine.heap.it.value
    assert @engine.error?
  end

  def test_splitl_msg
    o = @engine.parser.parse_immediate 'create s as string : "one two three"'
    o.run
    s = @engine.heap.root.children.first
    o = @engine.parser.parse_immediate "check s for splitl 7"
    o.run
    assert_equal 'one two', @engine.heap.it.value
    assert_equal 'one two three', s.value
  end

  def test_splitr_msg
    o = @engine.parser.parse_immediate 'create s as string : "one two three"'
    o.run
    s = @engine.heap.root.children.first
    o = @engine.parser.parse_immediate "check s for splitr 4"
    o.run
    assert_equal 'two three', @engine.heap.it.value
    assert_equal 'one two three', s.value
  end

  def test_split_list_msg_creates_children
    o = @engine.parser.parse_immediate 'create s as string : "one,two,three"'
    o.run
    o = @engine.parser.parse_immediate 'create dst as can'
    o.run

    o = @engine.parser.parse_immediate "tell s to split_list ',' dst"
    o.run

    assert_equal true, @engine.heap.it.value
    dst = @engine.heap.root.find_child( 'dst' )
    assert_equal 3, dst.child_count
    assert_equal 'one', dst.children[ 0 ].value
    assert_equal 'two', dst.children[ 1 ].value
    assert_equal 'three', dst.children[ 2 ].value
    assert_equal 'untyped', dst.children[ 0 ].type_display
    assert_equal 'one,two,three', @engine.heap.root.find_child( 's' ).value
  end

  def test_split_list_msg_reuses_existing_children_by_position
    o = @engine.parser.parse_immediate 'create s as string : "a,b"'
    o.run
    o = @engine.parser.parse_immediate 'create dst as can'
    o.run
    o = @engine.parser.parse_immediate 'create dst.first as string : x'
    o.run
    o = @engine.parser.parse_immediate 'create dst.second as string : y'
    o.run

    o = @engine.parser.parse_immediate "tell s to split_list ',' dst"
    o.run

    dst = @engine.heap.root.find_child( 'dst' )
    assert_equal 2, dst.child_count
    assert_equal 'first', dst.children[ 0 ].name
    assert_equal 'a', dst.children[ 0 ].value
    assert_equal 'second', dst.children[ 1 ].name
    assert_equal 'b', dst.children[ 1 ].value
  end

  def test_split_list_msg_creates_extra_children_for_extra_parts
    o = @engine.parser.parse_immediate 'create s as string : "a,b,c"'
    o.run
    o = @engine.parser.parse_immediate 'create dst as can'
    o.run
    o = @engine.parser.parse_immediate 'create dst.first as string : x'
    o.run

    o = @engine.parser.parse_immediate "tell s to split_list ',' dst"
    o.run

    dst = @engine.heap.root.find_child( 'dst' )
    assert_equal 3, dst.child_count
    assert_equal 'a', dst.children[ 0 ].value
    assert_equal 'b', dst.children[ 1 ].value
    assert_equal 'c', dst.children[ 2 ].value
    assert_equal true, @engine.heap.it.value
  end

  def test_split_list_msg_leaves_extra_existing_children_alone
    o = @engine.parser.parse_immediate 'create s as string : "a"'
    o.run
    o = @engine.parser.parse_immediate 'create dst as can'
    o.run
    o = @engine.parser.parse_immediate 'create dst.first as string : x'
    o.run
    o = @engine.parser.parse_immediate 'create dst.second as string : y'
    o.run

    o = @engine.parser.parse_immediate "tell s to split_list ',' dst"
    o.run

    dst = @engine.heap.root.find_child( 'dst' )
    assert_equal 2, dst.child_count
    assert_equal 'a', dst.children[ 0 ].value
    assert_equal 'y', dst.children[ 1 ].value
    assert_equal true, @engine.heap.it.value
  end

  def test_split_list_msg_via_alias
    o = @engine.parser.parse_immediate 'create s as string : "a,b"'
    o.run
    o = @engine.parser.parse_immediate 'create dst as can'
    o.run
    o = @engine.parser.parse_immediate 'create dst_alias as alias : dst'
    o.run

    o = @engine.parser.parse_immediate "tell s to split_list ',' dst_alias"
    o.run

    dst = @engine.heap.root.find_child( 'dst' )
    assert_equal 2, dst.child_count
    assert_equal 'a', dst.children[ 0 ].value
    assert_equal 'b', dst.children[ 1 ].value
  end

  def test_split_list_msg_missing_target_path
    o = @engine.parser.parse_immediate 'create s as string : "a,b"'
    o.run

    o = @engine.parser.parse_immediate "tell s to split_list ',' no.such.dst"
    o.run

    refute @engine.heap.it.value
    assert_equal Gloo::Core::NotFound.object( 'no.such.dst' ), @engine.heap.error.value
  end

  def test_split_list_msg_target_not_a_container
    o = @engine.parser.parse_immediate 'create s as string : "a,b"'
    o.run
    o = @engine.parser.parse_immediate 'create dst as string : x'
    o.run

    o = @engine.parser.parse_immediate "tell s to split_list ',' dst"
    o.run

    refute @engine.heap.it.value
    assert @engine.error?
  end

  def test_count_chars_msg
    o = Gloo::Objs::String.new @engine
    o.set_value 'hello'
    assert_equal 5, o.msg_count_chars
  end

  def test_count_words_msg
    o = Gloo::Objs::String.new @engine
    o.set_value 'one two three'
    assert_equal 3, o.msg_count_words
  end

  def test_count_lines_msg
    o = Gloo::Objs::String.new @engine
    o.set_value "line one\nline two\nline three"
    assert_equal 3, o.msg_count_lines
  end

  def test_that_it_not_is_a_container
    o = Gloo::Objs::String.new @engine
    refute o.is_container?
  end
  def test_format_for_html_sets_it
    @engine.parser.run 'create s as string'
    s = @engine.heap.root.children.first
    s.set_value "a\nb"
    @engine.parser.run 'tell s to format_for_html'
    assert_equal 'a<br/>b', @engine.heap.it.value
    assert_equal s.value, @engine.heap.it.value
  end

  def test_messages_on_an_empty_string_set_it
    o = Gloo::Objs::String.new( @engine )
    o.value = nil
    @engine.heap.it.set_to 'before'
    assert_equal '', o.msg_trim
    assert_equal '', @engine.heap.it.value
  end

  def test_split_list_on_an_empty_string_sets_it_true
    # Nothing to split, so nothing to do: that's still a success.
    o = Gloo::Objs::String.new( @engine )
    o.value = nil
    @engine.heap.it.set_to 'before'
    o.msg_split_list
    assert_equal true, @engine.heap.it.value
  end

  def format_for_html( text )
    o = Gloo::Objs::String.new( @engine )
    o.value = text
    return o.msg_format_for_html
  end

  def test_format_for_html_builds_a_string_without_warnings
    assert_no_deprecation_warnings { format_for_html( "a\n  \tb" ) }
  end

  def test_format_for_html_leading_spaces_appear_once
    assert_equal 'a<br/>&nbsp;&nbsp;b', format_for_html( "a\n  b" )
  end

  def test_format_for_html_leading_tabs
    assert_equal '&nbsp;&nbsp;&nbsp;&nbsp;x', format_for_html( "\tx" )
  end

  def test_format_for_html_mixed_indentation
    four = '&nbsp;' * 4
    assert_equal "#{four}&nbsp;&nbsp;x", format_for_html( "\t  x" )
    assert_equal "&nbsp;&nbsp;#{four}x", format_for_html( "  \tx" )
  end

  def test_format_for_html_keeps_inner_spaces
    assert_equal '&nbsp;a b', format_for_html( ' a b' )
  end

  def test_format_for_html_blank_line
    assert_equal 'a<br/><br/>b', format_for_html( "a\n\nb" )
  end

  def test_format_for_html_escapes_html
    assert_equal 'a&lt;b &amp; &quot;c&quot; it&#39;s', format_for_html( %q(a<b & "c" it's) )
  end

  # The spaces and returns it converts aren't escaped with the rest.
  def test_format_for_html_escapes_only_the_text
    assert_equal '&nbsp;&lt;b&gt;x&lt;/b&gt;<br/>y', format_for_html( " <b>x</b>\ny" )
  end

  def test_format_for_html_on_an_empty_value_sets_it
    o = Gloo::Objs::String.new( @engine )
    o.value = nil
    @engine.heap.it.set_to 'before'
    o.msg_format_for_html
    assert_equal '', @engine.heap.it.value
  end

  # Run each command; 'it' after the last.
  def run_all( *cmds )
    cmds.each { |c| @engine.parser.run c }
    return @engine.heap.it.value
  end

  def test_sub_with_a_group_in_either_param
    assert_equal 'hello WOrld', run_all( 'create s as string : "hello world"',
                                         "tell s to sub ( 'w' + 'o' ) 'WO'" )
    assert_equal 'hexylo WOrld', run_all( "tell s to sub 'l' ( 'x' + 'y' )" )
  end

  def test_gsub_with_a_group
    assert_equal 'xxbbxx', run_all( 'create s as string : "aabbaa"', "tell s to gsub ( 'a' ) 'x'" )
  end

  def test_split_with_groups
    run_all( 'create s as string : "one two three"', 'create n as int : 4' )
    assert_equal 'two', run_all( 'tell s to split n ( n + 3 )' )
  end

  def test_index_of_with_groups
    run_all( 'create s as string : "hello world"', 'create n as int : 2' )
    assert_equal 7, run_all( "tell s to index_of 'o' ( n + 3 )" )
    assert_equal 6, run_all( "tell s to index_of ( 'w' + 'o' )" )
  end

  def test_split_list_with_a_computed_target
    run_all( 'create s as string : "a b"', 'create n as int : 2', 'create p2 as can' )
    assert_equal true, run_all( "tell s to split_list ( ' ' ) ( 'p' n )" )
    assert_equal 'b', Gloo::Core::Pn.new( @engine, 'p2.2' ).resolve.value
  end

  def test_sub_and_split_need_two_params
    run_all( 'create s as string : "hello"' )
    [ "tell s to sub 'l'", "tell s to gsub 'l'", 'tell s to split 1' ].each do |cmd|
      @engine.heap.error.clear
      assert_equal false, run_all( cmd ), cmd
      assert_equal Gloo::Core::Obj::MISSING_PARAM_ERR, @engine.heap.error.value, cmd
      assert_equal Gloo::Core::Error::SYNTAX, @engine.heap.error.kind, cmd
    end
    assert_equal 'hello', @engine.heap.root.find_child( 's' ).value
  end

  def test_a_param_that_fails_stops_the_message
    run_all( 'create s as string : "hello"' )
    @engine.heap.error.clear
    assert_equal false, run_all( "tell s to sub no.such 'x'" )
    assert_equal Gloo::Core::Error::RUNTIME, @engine.heap.error.kind
    assert_equal 'hello', @engine.heap.root.find_child( 's' ).value
  end

  def test_a_missing_object_as_the_param_is_reported
    @engine.parser.parse_immediate( "create s as string : 'hello'" ).run
    assert_missing_param_reported 's', 'starts_with?', 'ends_with?', 'splitl', 'splitr',
                                  'substring?', 'gen_alphanumeric', 'gen_hex', 'gen_base64',
                                  'word_wrap'
    assert_equal 'hello', @engine.heap.root.find_child( 's' ).value
  end
end
