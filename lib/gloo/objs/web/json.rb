# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2020 Eric Crane.  All rights reserved.
#
# JSON data.
#
require 'json'

module Gloo
  module Objs
    class Json < Gloo::Core::Obj

      KEYWORD = 'json'.freeze
      KEYWORD_SHORT = 'json'.freeze
      # The key for the value of an object that also has children.
      VALUE_KEY = '_value'.freeze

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
      # Set the value with any necessary type conversions.
      #
      def set_value( new_value )
        self.value = new_value.to_s
      end

      #
      # Does this object support multi-line values?
      # Initially only true for scripts.
      #
      def multiline_value?
        return false
      end

      #
      # Get the number of lines of text.
      #
      def line_count
        return value.split( "\n" ).count
      end

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + %w[get set parse pretty]
      end

      #
      # Make the JSON pretty.
      #
      def msg_pretty
        return unless self.value

        json = nil
        return false unless attempt( "parse the JSON in #{pn}", JSON::ParserError ) do
          json = JSON.parse( self.value )
          json = JSON.parse( json ) if self.value.start_with?( '"{' )
        end
        pretty = JSON.pretty_generate( json )
        set_value pretty
        @engine.heap.it.set_to pretty
        return pretty
      end

      #
      # Get a value from the JSON data.
      # The additional parameter is the path to the value.
      #
      def msg_get
        unless @params&.token_count&.positive?
          @engine.syntax_err 'Missing path to the value!'
          @engine.heap.it.set_to false
          return false
        end

        expr = Gloo::Expr::Expression.new( @engine, @params.tokens )
        data = expr.evaluate
        if data.nil?
          @engine.heap.it.set_to false
          return false
        end

        field = nil
        return false unless attempt( "parse the JSON in #{pn}", JSON::ParserError ) do
          field = Gloo::Objs::Json.get_value_in_json self.value, data
        end
        @engine.heap.it.set_to field
        return field
      end

      #
      # Convert the target object to JSON and set the value of
      # this JSON to that value.
      #
      def msg_set
        if @params&.token_count&.positive?
          path = param_path( 0 )
          return @engine.heap.it.set_to( false ) unless path

          pn = Gloo::Core::Pn.new( @engine, path )
          unless pn&.exists?
            @engine.err Gloo::Core::NotFound.object( path )
            return @engine.heap.it.set_to( false )
          end
        else
          @engine.syntax_err 'Source path for objects is required'
          return @engine.heap.it.set_to( false )
        end
        parent = pn.resolve

        h = Json.convert_obj_to_hash( parent )
        json = JSON.parse( h.to_json )
        json = JSON.pretty_generate( json )

        set_value json
        @engine.heap.it.set_to json
        return json
      end

      #
      # Parse the JSON data and put it in objects.
      # The additional parameter is the path to the destination
      # for the parsed objects. 'it' is true once they're built, or
      # false if the destination or the JSON is bad.
      #
      def msg_parse
        if @params&.token_count&.positive?
          path = param_path( 0 )
          return @engine.heap.it.set_to( false ) unless path

          pn = Gloo::Core::Pn.new( @engine, path )
          unless pn&.exists?
            @engine.err Gloo::Core::NotFound.object( path )
            return @engine.heap.it.set_to( false )
          end
        else
          @engine.syntax_err 'Destination path for parsed objects is required'
          return @engine.heap.it.set_to( false )
        end
        parent = pn.resolve

        json = nil
        return false unless attempt( "parse the JSON in #{self.pn}", JSON::ParserError ) do
          json = JSON.parse( self.value )
        end
        Gloo::Convert::DataTree.new( @engine, value_key: VALUE_KEY ).fill( parent, json )
        return @engine.heap.it.set_to( true )
      end

      # ---------------------------------------------------------------------
      #    JSON Helper functions
      # ---------------------------------------------------------------------

      # 
      # Convert the object to JSON.
      # 
      def self.convert_obj_to_json( obj )
        h = obj ? convert_obj_to_hash( obj ) : {}
        json = JSON.parse( h.to_json )
        json = JSON.pretty_generate( json )
        return json
      end

      #
      # Convert the object to data for JSON: a container is an object
      # (an empty one too), an array a JSON array, anything else its
      # value (see Gloo::Convert::DataTree).
      #
      def self.convert_obj_to_hash( obj )
        return Gloo::Convert::DataTree.new( obj.engine, value_key: VALUE_KEY ).data_of( obj )
      end

      # 
      # Parse the JSON data and look for the value within it.
      # 
      def self.get_value_in_json( json, path_to_value )
        data = JSON.parse( json )
        path_to_value.to_s.split( '.' ).each do |segment|
          data = case data
                 when Hash then data[ segment ]
                 when ::Array then segment.match?( /\A\d+\z/ ) ? data[ segment.to_i ] : nil
                 end
          return nil if data.nil?
        end
        return data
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
          :description => 'JSON data in a text string. Declare it ' \
            'inline, in a BEGIN/END block, or assign it at run time: a ' \
            'single-quoted literal keeps its double quotes, so ' \
            'putting a JSON string into the object works.',
          :messages => [
            'get {path} — Get a value from the JSON data. Example: tell myjson to get \'title\'. The parameter is the path in JSON to the value we want. The value is put into it.',
            'set {obj.path} — Convert an object to an approximate JSON value. Example: tell myjson to set my.object. The parameter is the path to the object used as the source. A container becomes a JSON object (an empty one is {}), an array a JSON array, and anything else its value. An object with both a value and children becomes a JSON object with its value under the key _value, first: {"_value": "notes.md", "title": "T"}.',
            'parse {dst.path} — Parse the JSON data and put values in the object specified by the parameter; it will be true. A JSON object becomes a container, a JSON array an array (plain values keep their type; parsing into an existing array replaces its items), and a plain value an untyped child. A _value key is the object\'s own value, not a child, so set then parse gives the same objects back. If the destination is missing or the JSON is bad, that is an error and it will be false. Example: tell myjson to parse (path.to.dst).',
            'pretty — Make the JSON format pretty. The value of the json is changed. It will have the pretty JSON.'
          ],
          :examples => <<~EXAMPLES.strip
            #
            # Get values from within a JSON object.
            #

            json_get [can] :
              on_load [script] :
                tell json_get.payload to get 'msg'
                show it
                tell json_get.payload to get 'sub.data'
                show it
                tell json_get.payload to get 'sub.child.msg'
                show it
              payload [json] : BEGIN
                { "msg":"The message from inside a JSON block",
                  "sub":{"data":"in sub-object",
                    "child":{"msg":"third level"}} }
                END

            #
            # JSON arrays become arrays, and back.
            #

            json_list [can] :
              data [json] : {"tags": ["a", "b"], "people": [{"name": "Ann"}]}
              out [can] :
              back [json] :
              on_load [script] :
                tell json_list.data to parse json_list.out
                show json_list.out.tags.1
                show json_list.out.people.0.name
                tell json_list.back to set json_list.out
                show json_list.back
          EXAMPLES
        }
      end

    end
  end
end
