require 'test_helper'
require 'minitest/mock'

class HttpGetTest < BaseEngineTest

  def test_the_typename
    assert_equal 'http_get', Gloo::Objs::HttpGet.typename
  end

  def test_the_short_typename
    assert_equal 'get', Gloo::Objs::HttpGet.short_typename
  end

  def test_doc_data
    data = Gloo::Objs::HttpGet.doc_data
    assert_equal Gloo::Objs::HttpGet.typename, data[:name]
    assert_equal Gloo::Objs::HttpGet.short_typename, data[:shortcut]
  end

  def test_find_type
    assert @dic.find_obj( 'get' )
    assert @dic.find_obj( 'GET' )
    assert @dic.find_obj( 'http_get' )
  end

  def test_messages
    msgs = Gloo::Objs::HttpGet.messages
    assert msgs
    assert msgs.include?( 'run' )
    assert msgs.include?( 'unload' )
  end

  def test_adds_children_on_create
    o = Gloo::Objs::HttpGet.new @engine
    assert o.add_children_on_create?
  end

  def test_that_children_are_added_on_create
    i = @engine.parser.parse_immediate 'create g as get'
    i.run
    assert_equal 1, @engine.heap.root.child_count
    obj = @engine.heap.root.children.first
    assert obj
    assert_equal 'g', obj.name
    assert_equal 3, obj.child_count
    assert_equal 'uri', obj.children.first.name
    assert_equal 'params', obj.children[ 1 ].name
    assert_equal 'result', obj.children.last.name
  end

  # 
  # TODO: re-enable this test when we have a way to mock HTTP requests
  # 
  # def test_running_get
  #   i = @engine.parser.parse_immediate 'create g as get'
  #   i.run
  #   g = @engine.heap.root.children.first
  #   assert_equal 3, g.child_count
  #   result = g.children.last
  #   assert result.value.blank?

  #   i = @engine.parser.parse_immediate "put 'https://ecrane.us/api/v1/test' into g.uri"
  #   i.run
  #   i = @engine.parser.parse_immediate 'run g'
  #   i.run
  #   refute result.value.blank?
  # end

  def test_run_sets_it
    @engine.parser.run 'create g as get'
    @engine.parser.run 'put "https://example.com" into g.uri'
    Gloo::Objs::HttpGet.stub( :invoke_request, 'the body' ) do
      @engine.parser.run 'run g'
    end
    assert_equal 'the body', @engine.heap.it.value
    assert_equal 'the body', @engine.heap.root.children.first.children.last.value
  end

  def test_run_with_a_network_failure_is_an_error
    @engine.parser.run 'create g as get'
    @engine.parser.run 'put "https://no-such-host.invalid/" into g.uri'
    @engine.heap.it.set_to 'before'
    failing = ->( *_ ) { raise SocketError, 'Failed to open TCP connection' }
    Gloo::Objs::HttpGet.stub( :invoke_request, failing ) do
      @engine.parser.run 'run g'
    end
    assert_includes @engine.heap.error.value, 'Could not get https://no-such-host.invalid/: Failed to open TCP connection'
    assert_equal false, @engine.heap.it.value
  end

  # The URL that running g asks for.
  def requested_url
    url = nil
    record_url = ->( u, _skip ) { url = u; 'the body' }
    Gloo::Objs::HttpGet.stub( :invoke_request, record_url ) { @engine.parser.run 'run g' }
    return url
  end

  def test_params_are_escaped
    @engine.parser.run 'create g as get'
    @engine.parser.run 'put "https://example.com/" into g.uri'
    @engine.parser.run 'create g.params.q as string : salt & pepper'
    assert_equal 'https://example.com/?q=salt%20%26%20pepper', requested_url
    @engine.parser.run 'put "a=b/c?d+e%f#é" into g.params.q'
    assert_equal 'https://example.com/?q=a%3Db%2Fc%3Fd%2Be%25f%23%C3%A9', requested_url
  end

  def test_params_that_are_not_text
    @engine.parser.run 'create g as get'
    @engine.parser.run 'put "https://example.com/" into g.uri'
    @engine.parser.run 'create g.params.n as int : -7'
    @engine.parser.run 'create g.params.lat as string : 36.72'
    @engine.parser.run 'create g.params.none'
    assert_equal 'https://example.com/?n=-7&lat=36.72&none=', requested_url
  end

  def test_params_are_added_to_a_query_string_in_the_uri
    @engine.parser.run 'create g as get'
    @engine.parser.run 'create g.params.p as int : 2'
    @engine.parser.run 'create g.params.q as int : 3'
    { 'https://a.com/x' => 'https://a.com/x?p=2&q=3',
      'https://a.com/x?a=1' => 'https://a.com/x?a=1&p=2&q=3',
      'https://a.com/x?' => 'https://a.com/x?p=2&q=3',
      'https://a.com/x?a=1&' => 'https://a.com/x?a=1&p=2&q=3' }.each do |uri, expected|
      @engine.parser.run "put '#{uri}' into g.uri"
      assert_equal expected, requested_url
    end
  end

  def test_running_again_asks_for_the_same_url
    @engine.parser.run 'create g as get'
    @engine.parser.run "put 'https://a.com/x' into g.uri"
    @engine.parser.run 'create g.params.p as int : 2'
    2.times { assert_equal 'https://a.com/x?p=2', requested_url }
    assert_equal 'https://a.com/x', @engine.heap.root.find_child( 'g' ).find_child( 'uri' ).value
  end

  def test_the_uri_itself_is_not_escaped
    @engine.parser.run 'create g as get'
    @engine.parser.run 'put "https://example.com/a?b=c&d=e" into g.uri'
    @engine.parser.run 'unload g.params'
    assert_equal 'https://example.com/a?b=c&d=e', requested_url
  end

  def test_full_url_value_builds_a_string_without_warnings
    @engine.parser.run 'create g as get'
    @engine.parser.run 'put "https://example.com" into g.uri'
    @engine.parser.run 'create g.params.a as string : 1'
    @engine.parser.run 'create g.params.b as string : 2'
    url = nil
    # Stub the request and keep the URL it was given.
    record_url = ->( u, _skip ) { url = u; 'the body' }
    assert_no_deprecation_warnings do
      Gloo::Objs::HttpGet.stub( :invoke_request, record_url ) do
        @engine.parser.run 'run g'
      end
    end
    assert_equal 'https://example.com?a=1&b=2', url
  end

end
