require 'test_helper'
require 'socket'

class HttpTextTest < BaseEngineTest

  #
  # A reply with the body, as the plain bytes Ruby gives, and the
  # charset from its headers.
  #
  def reply( body, charset = nil )
    params = charset ? { 'charset' => charset } : {}
    return Struct.new( :body, :type_params ).new( body&.b, params )
  end

  def test_text_is_utf8
    text = Gloo::Objs::HttpText.of( reply( 'café' ) )
    assert_equal 'café', text
    assert_equal 'café ☑', text + ' ☑'
    assert_equal 'café', Gloo::Objs::HttpText.of( reply( 'café', '"UTF-8"' ) )
  end

  def test_text_in_another_encoding_is_converted
    assert_equal 'café', Gloo::Objs::HttpText.of( reply( "caf\xE9", 'iso-8859-1' ) )
  end

  def test_an_unknown_encoding_is_taken_as_utf8
    assert_equal 'café', Gloo::Objs::HttpText.of( reply( 'café', 'no-such-thing' ) )
  end

  def test_what_isnt_text_is_left_alone
    bytes = "\x89PNG\xFF".b
    assert_equal bytes, Gloo::Objs::HttpText.of( reply( bytes ) )
    assert_equal Encoding::BINARY, Gloo::Objs::HttpText.of( reply( bytes ) ).encoding
    assert_nil Gloo::Objs::HttpText.of( reply( nil ) )
  end

  # A real reply, and an http_get with no params container.
  def test_get_from_a_server
    server = TCPServer.new( '127.0.0.1', 0 )
    asked = nil
    thread = Thread.new do
      client = server.accept
      asked = client.gets
      nil until client.gets == "\r\n"
      client.write "HTTP/1.1 200 OK\r\nContent-Length: 5\r\nConnection: close\r\n\r\ncafé"
      client.close
    end

    @engine.parser.run 'create g as can'
    get = Gloo::Objs::HttpGet.new( @engine )
    get.name = 'web'
    @engine.heap.root.add_child( get )
    @engine.factory.create_string 'uri', "http://127.0.0.1:#{server.addr[ 1 ]}/x", get
    @engine.parser.run 'run web'
    thread.join( 5 )

    refute @engine.error?
    assert_equal 'café', @engine.heap.it.value
    assert_match( %r{\AGET /x HTTP}, asked )
  ensure
    server&.close
  end

end
