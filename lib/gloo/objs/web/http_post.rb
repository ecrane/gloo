# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# An object that can post JSON to a URI.
#
require 'net/http'
require 'uri'
require 'json'

module Gloo
  module Objs
    class HttpPost < Gloo::Core::Obj

      KEYWORD = 'http_post'.freeze
      KEYWORD_SHORT = 'post'.freeze
      URL = 'uri'.freeze
      BODY = 'body'.freeze
      RESULT = 'result'.freeze
      SKIP_SSL_VERIFY = 'skip_ssl_verify'.freeze

      #
      # The name of the object type.
      #
      def self.typename
        return KEYWORD
      end

      #
      # The short name of the object type.
      #
      def self.short_typename
        return KEYWORD_SHORT
      end

      #
      # Get the URI from the child object.
      # Returns nil if there is none.
      #
      def uri_value
        return find_child_value URL
      end

      #
      # Get all the children of the body container and
      # convert to JSON that will be sent in the HTTP body.
      #
      def body_as_json
        h = {}

        body = find_child_resolve_alias BODY
        body.children.each do |child|
          child_val = Gloo::Objs::Alias.resolve_alias( @engine, child )
          h[ child.name ] = child_val.value
        end

        return h.to_json
      end

      #
      # Set the result of the API call.
      #
      def update_result( data )
        @engine.heap.it.set_to data
        r = find_child_resolve_alias RESULT
        return unless r

        r.set_value data
      end

      # ---------------------------------------------------------------------
      #    Children
      # ---------------------------------------------------------------------

      #
      # Does this object have children to add when an object
      # is created in interactive mode?
      # This does not apply during obj load, etc.
      #
      def add_children_on_create?
        return true
      end

      #
      # Add children to this object.
      # This is used by containers to add children needed
      # for default configurations.
      #
      def add_default_children
        fac = @engine.factory
        fac.create_string URL, 'https://web.site/', self
        fac.create_can BODY, self
      end

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + [ 'run' ]
      end

      #
      # Post the content to the endpoint.
      #
      def msg_run
        uri = uri_value
        return unless uri

        @engine.log.debug "posting to: #{uri}"
        body = self.body_as_json
        @engine.log.debug "posting body: #{body}"
        result = nil
        return false unless attempt( "post to #{uri}", *HttpGet::NETWORK_ERRORS ) do
          result = Gloo::Objs::HttpPost.post_json( uri, body, skip_ssl_verify? )
        end
        @engine.log.debug result.code
        @engine.log.debug result.message

        self.update_result HttpText.of( result )
      end

      # ---------------------------------------------------------------------
      #    Static functions
      # ---------------------------------------------------------------------

      #
      # Post the content to the endpoint.
      #
      def self.post_json( url, body, skip_ssl_verify = false )
        uri = URI( url )
        params = { use_ssl: uri.scheme == 'https' }
        params[ :verify_mode ] = ::OpenSSL::SSL::VERIFY_NONE if skip_ssl_verify

        Net::HTTP.start( uri.host, uri.port, params ) do |http|
          request = Net::HTTP::Post.new uri
          request.content_type = 'application/json'
          request.body = body

          return http.request( request )  # returns Net::HTTPResponse object
        end
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Should we skip SSL verification during the request?
      #
      def skip_ssl_verify?
        return find_child_value( SKIP_SSL_VERIFY ) || false
      end

      # ---------------------------------------------------------------------
      #    Object Documentation
      # ---------------------------------------------------------------------

      #
      # Get the object's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'Perform an HTTP Post.',
          :children => [
            "uri (string) — Example: 'https://web.site/'. The URI for the HTTP Post.",
            'body (container) — Collection of parameters for the HTTP Post.',
            'result (string) — The result of the request. Whatever was returned in the body of the HTTP POST. Text is converted to UTF-8 if it is in another encoding.',
            'skip_ssl_verify (boolean) — Optional. Skip the SSL verification as part of the request.'
          ],
          :messages => [
            'run — Run the HTTP Post, sending the body data to the endpoint specified in the URI. The result child (if there is one) gets the response body. It will have the response body.'
          ],
          :examples => <<~EXAMPLES.strip
            post [post] :
              txt [str] : Message from gloo!
              uri [str] : https://my.service.com/my-long-token
              body [can] :
                text [alias] : post.txt
                username [str] : me
              on_load [script] : run post
          EXAMPLES
        }
      end

    end
  end
end
