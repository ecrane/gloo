# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# An data/value object.
# Derives from the Baseo object.  Is not a verb.
#

module Gloo
  module Core
    class Obj < Baseo

      MISSING_PARAM_ERR = 'Missing parameter!'.freeze

      attr_reader :value, :children, :parent

      # The engine the object belongs to.
      attr_reader :engine

      # The object's documentation: the cleaned comment block declared
      # immediately above it in its source file (Source::ObjNode#doc),
      # copied on at load time by FileLoader. '' for an object with no
      # such comment, or one created at run time. Loader-set only --
      # there's no verb/message path to change it, so it can't drift
      # from what the file actually says.
      attr_accessor :doc

      #
      # Set the object's value, and announce the change to the running
      # app (so a control showing it can update at once), unless the
      # change is made quietly (Engine#without_sync). Every write to a
      # heap object's value comes here: set_value and put both end in it.
      #
      def value=( new_value )
        @value = new_value
        @engine&.value_changed( self )
      end

      #
      # Set up the object.
      #
      def initialize( engine )
        @engine = engine
        @value = ''
        @doc = ''
        @children = []
        @parent = nil
      end

      #
      # Register object types when they are loaded.
      #
      def self.inherited( subclass )
        Dictionary.instance.register_obj( subclass )
      end

      #
      # The name of the object type.
      #
      def self.typename
        raise 'this method should be overriden'
      end

      #
      # The object type, suitable for display.
      #
      def type_display
        return self.class.typename
      end

      #
      # Set the parent for the object.
      #
      def set_parent( obj )
        @parent = obj
      end

      # Is this the container a definition's copies are in (Copies)?
      # Never saved, never copied, and skipped going up from a copy.
      attr_writer :holds_copies

      #
      # Is this the container a definition's copies are in (Copies)?
      #
      def holds_copies?
        return @holds_copies == true
      end

      #
      # The object one level up, as ^ counts levels: its parent. From a
      # copy (Copies) it's the definition's parent, since a copy
      # behaves as if it stood in the definition's place.
      #
      def up
        return @parent unless @parent&.holds_copies?

        return @parent.parent&.up
      end

      #
      # Is this the root object?
      #
      def root?
        return false if @parent
        return false unless name&.downcase == 'root'

        return true
      end

      # Can this object be created?
      # This is true by default and only false for some special cases
      # such as the System object.
      def self.can_create?
        true
      end

      #
      # Get the path and name to this object.
      # Paths are always relative to root, so root itself has no
      # path/name segment of its own.
      #
      def pn
        return '' if self.root?

        str = self.name
        p = self.parent
        while p && !p.root?
          str = "#{p.name}.#{str}"
          p = p.parent
        end
        return str
      end

      #
      # Generic function to get display value.
      # Can be used for debugging, etc.
      #
      def display_value
        return self.pn
      end

      # ---------------------------------------------------------------------
      #    Value
      # ---------------------------------------------------------------------

      #
      # Set the value with any necessary type conversions.
      #
      def set_value( new_value )
        self.value = new_value
      end

      #
      # Get the value for display purposes.
      #
      def value_display
        return self.value.to_s
      end

      #
      # Does this object support multi-line values?
      # Initially only true for scripts.
      #
      def multiline_value?
        return false
      end

      #
      # Is the value a String?
      #
      def value_string?
        return self.value.is_a? String
      end

      #
      # Is the value an Array?
      #
      def value_is_array?
        return self.value.is_a? Array
      end

      #
      # Is the value a blank string?
      #
      def value_is_blank?
        return true if value.nil?

        return self.value.to_s.strip.empty?
      end

      # 
      # Value for a SQL query.
      # 
      def sql_value
        return self.value
      end

      # 
      # Is this an alias to another object?
      # 
      def is_alias?
        return self.type_display == Gloo::Objs::Alias.typename
      end

      # 
      # Is this a container object?
      # 
      def is_container?
        # An array is a kind of container.
        return self.is_a?( Gloo::Objs::Container )
      end

      #
      # Does creating an object in this one always add a new child at
      # the end (an array), rather than finding one by name?
      #
      def appends_children?
        return false
      end

      # 
      # Is this a function object?
      # 
      def is_function?
        return self.type_display == Gloo::Objs::Function.typename
      end


      # ---------------------------------------------------------------------
      #    Children
      # ---------------------------------------------------------------------

      #
      # Find a child of the given name.
      # If found, return it.  If not found create it.
      #
      def find_add_child( name, type )
        child = self.find_child( name )
        return child if child

        params = { :name => name,
                   :type => type,
                   :value => nil,
                   :parent => self }
        return @engine.factory.create params
      end

      #
      # Add a child object to the container.
      #
      def add_child( obj )
        @children << obj
        obj.set_parent self
      end

      #
      # Get the number of children.
      #
      def child_count
        return @children.count
      end

      #
      # Does this object contain an object with the given name?
      #
      def contains_child?( name )
        @children.each do |o|
          return true if name.to_s.downcase == o.name.downcase
        end
        return false
      end

      #
      # Find a child object with the given name.
      #
      def find_child( name )
        if name.end_with?( Gloo::Objs::Alias::ALIAS_REFERENCE )
          name = name[ 0..-2 ]
        end

        @children.each do |o|
          return o if name.downcase == o.name.downcase
        end

        if is_alias?
          redirect = self.target_pn.resolve
          return redirect&.find_child( name )
        end
        return nil
      end

      # 
      # Find a child, resolve any alias references.
      # This returns the object, not the value.
      # 
      def find_child_resolve_alias( name )
        o = find_child name
        return nil unless o

        o = Gloo::Objs::Alias.resolve_alias( @engine, o )
        return o
      end

      # 
      # Find a child, resolve any alias references,
      # and return the object's value.
      # 
      def find_child_value( name )
        o = find_child name
        return nil unless o

        o = Gloo::Objs::Alias.resolve_alias( @engine, o )
        return o&.value
      end

      #
      # Get the index of the child with the given name.
      # 
      def child_index( name )
        @children.each_with_index do |o, i|
          return i if name.downcase == o.name.downcase
        end
        return nil
      end

      #
      # A copy of this object as it is now, with everything in it, under
      # a new name if one is given. It's nowhere in the heap until it's
      # added to a parent. Nothing runs and no change is announced. What
      # is running or open (a timer on the clock, a window) isn't in the
      # copy, and nor are the copies made of anything in it (Copies).
      #
      def copy( new_name = nil )
        obj = self.class.new( @engine )
        obj.name = new_name || @name.dup
        obj.doc = @doc
        obj.take_state( self )
        return obj
      end

      #
      # Take the value and copies of the children of the object this is a
      # copy of. A type that keeps more that belongs in a copy overrides
      # this and calls super.
      #
      def take_state( source )
        @value = Obj.copy_value( source.value )
        @children = source.children.reject( &:holds_copies? ).map( &:copy )
        @children.each { |child| child.set_parent( self ) }
      end

      #
      # A copy of a value, so changing one in place doesn't change the
      # other.
      #
      def self.copy_value( value )
        case value
        when String then return value.dup
        when Array then return value.map { |v| copy_value( v ) }
        when Hash then return value.transform_values { |v| copy_value( v ) }
        else return value
        end
      end

      #
      # Delete all children from the container. They leave the heap
      # (see leaving_heap).
      #
      def delete_children
        @children.reverse.each do |o|
          o.leaving_heap
          self.remove_child o
        end
      end

      #
      # The object is leaving the heap: unloaded, reloaded, or deleted
      # with its container's children; not when it's moved. It and
      # everything in it can let go of what they hold outside the heap
      # (a [timer] its place on the clock). A type that does overrides
      # this and calls super.
      #
      def leaving_heap
        @children.each( &:leaving_heap )
      end

      #
      # Remove the object from the children collection.
      #
      def remove_child( obj )
        @children.delete obj
      end

      # Does this object have children to add when an object
      # is created in interactive mode?
      # This does not apply during obj load, etc.
      def add_children_on_create?
        return false
      end

      # Add children to this object.
      # This is used by containers to add children needed
      # for default configurations.
      def add_default_children
        # Override this.
      end

      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return %w[save reload unload blank? contains? responds_to? doc source_file source_dir]
      end

      #
      # Can this object receive a message?
      #
      def can_receive_message?( msg )
        msgs = self.class.messages
        return msgs.include?( msg.strip.downcase )
      end

      #
      # Run a step of a message that can fail on ordinary bad input or
      # the outside world (invalid JSON, an unknown host, a wrong key).
      # Returns true if the block ran. If it raises one of the given
      # exception classes, report it as a gloo error ("Could not
      # {action}: {reason}"), put false into it (unless set_it is
      # false, for an action that doesn't set it), and return false.
      # Any other exception is left alone, so a real bug still shows
      # up as one.
      #
      #   return false unless attempt( 'parse the JSON', JSON::ParserError ) do
      #     json = JSON.parse( value )
      #   end
      #
      def attempt( action, *errors, set_it: true )
        yield
        return true
      rescue *errors => e
        @engine.err "Could not #{action}: #{e.message}"
        @engine.heap.it.set_to false if set_it
        return false
      end

      #
      # Sent this object the given message.
      #
      def send_message( msg, params = nil )
        @params = params
        return self.dispatch msg if self.can_receive_message? msg

        # The message never ran, so there is no result.
        @engine.err "Object #{self.name} cannot receive message #{msg}"
        @engine.heap.it.set_to false
        return false
      end

      #
      # The message's parameters, one entry per parameter: each is the
      # list of its tokens, either a single token or a whole ( ... )
      # group, so a group can be one parameter: sub ( 'a' + 'b' ) 'x'.
      #
      def param_groups
        return [] unless @params&.token_count&.positive?

        tokens = Gloo::Expr::Expression.split_parens( @params.tokens )
        groups = []
        i = 0
        while i < tokens.length
          last = param_group_end( tokens, i )
          groups << tokens[ i..last ]
          i = last + 1
        end
        return groups
      end

      #
      # Are there at least the given number of parameters? If not, it's
      # a syntax error, and it is false.
      #
      def params_given?( count )
        return true if param_groups.length >= count

        @engine.syntax_err MISSING_PARAM_ERR
        @engine.heap.it.set_to false
        return false
      end

      #
      # Work out the parameter at the given index as a value. Returns
      # the value and whether it worked: false if working it out
      # reported a problem (it is then false).
      #
      def param_value( index )
        errors_before = @engine.heap.error.error_count
        value = Gloo::Expr::Expression.new( @engine, param_groups[ index ] || [] ).evaluate
        return value, true if @engine.heap.error.error_count == errors_before

        @engine.heap.it.set_to false
        return value, false
      end

      #
      # Work out all of the message's parameters as one expression, as
      # in starts_with? 'a' + n. Returns the value and whether it
      # worked: false if working it out reported a problem, such as a
      # missing object (it is then false).
      #
      def params_value
        errors_before = @engine.heap.error.error_count
        value = Gloo::Expr::Expression.new( @engine, @params.tokens ).evaluate
        return value, true if @engine.heap.error.error_count == errors_before

        @engine.heap.it.set_to false
        return value, false
      end

      #
      # The parameter at the given index as an object path: the token as
      # written, or for a ( ... ) group, the path it works out to (a
      # computed path). Nil if a group couldn't be worked out (reported).
      #
      def param_path( index )
        tokens = param_groups[ index ] || []
        return tokens.first unless tokens.length > 1

        value, ok = param_value( index )
        return ok ? value.to_s : nil
      end

      #
      # The index of the last token of the parameter starting at index
      # i: the ')' that closes a group (or the end, if it never closes,
      # already a syntax error), otherwise i itself.
      #
      def param_group_end( tokens, i )
        return i unless tokens[ i ] == Gloo::Expr::Expression::OPEN_PAREN

        depth = 0
        ( i...tokens.length ).each do |j|
          depth += 1 if tokens[ j ] == Gloo::Expr::Expression::OPEN_PAREN
          depth -= 1 if tokens[ j ] == Gloo::Expr::Expression::CLOSE_PAREN
          return j if depth.zero?
        end
        return tokens.length - 1
      end

      #
      # Dispatch the message to the object.
      #
      def dispatch( msg )
        o = "msg_#{msg}"
        if self.respond_to? o
          self.public_send( o )
          return true
        else
          @engine.err "Message #{msg} not implemented"
          @engine.heap.it.set_to false
          return false
        end
      end

      #
      # Send the object the unload message.
      # This will unload the object but the rest of the engine state will
      # remain unchanged.
      #
      def msg_unload
        if self.root?
          @engine.err 'Cannot unload the root object.'
          return
        end

        @engine.persist_man.unload self
      end

      #
      # Send the object the save message: tell it to save itself,
      # rather than going through the save verb. Same rules as
      # `save {path.to.object}` -- saves every file that owns a
      # declaration in this object's root, or saves fresh to a default
      # path if it isn't mapped to a file yet.
      #
      def msg_save
        if self.root?
          @engine.err 'Cannot save the root object.'
          return
        end

        @engine.persist_man.save self.pn
      end

      #
      # Send the object the reload message.
      # Note that this will only work for objects with file assoications.
      # This will reload the object but the rest of the engine state will
      # remain unchanged.
      #
      def msg_reload
        if self.root?
          @engine.err 'Cannot reload the root object.'
          return
        end

        @engine.persist_man.reload self
      end

      # 
      # Check to see if the simple value is blank.
      # Children aren't considered; use contains? for those.
      # 
      def msg_blank?
        val_blank = value.blank?
        @engine.heap.it.set_to val_blank
        return val_blank
      end

      # 
      # Check to see if there are children.
      # 
      def msg_contains?
        has_children = child_count.positive?
        @engine.heap.it.set_to has_children
        return has_children
      end

      # 
      # Check to see if the object responds to a message.
      # 
      def msg_responds_to?
        if @params&.token_count&.positive?
          data, ok = params_value
          return false unless ok

          result = self.can_receive_message?( data )
          @engine.heap.it.set_to result
          return result
        else
          @engine.heap.it.set_to false
          return false
        end
      end

      #
      # Get this object's documentation -- the comment block declared
      # immediately above it in its source file, cleaned up. Puts the
      # result into 'it' rather than printing, same as other
      # value-returning messages (count, down, blank?, ...).
      #
      def msg_doc
        @engine.heap.it.set_to self.doc
        return self.doc
      end

      #
      # The path of the file this object was loaded from, into 'it';
      # blank if it didn't come from a file.
      #
      def msg_source_file
        path = @engine.persist_man.source_file_of( self ).to_s
        @engine.heap.it.set_to path
        return path
      end

      #
      # The folder of the file this object was loaded from, with no
      # trailing slash, into 'it'; blank if it didn't come from a file.
      #
      def msg_source_dir
        path = @engine.persist_man.source_file_of( self )
        dir = path ? File.dirname( path ) : ''
        @engine.heap.it.set_to dir
        return dir
      end


      # ---------------------------------------------------------------------
      #    Render
      # ---------------------------------------------------------------------

      # 
      # Render the object.
      # By default this is just the object's value.
      # The render_ƒ is 'render_html', 'render_text', 'render_json', etc.
      # 
      def render render_ƒ
        return self.value.to_s
      end


      # ---------------------------------------------------------------------
      #    Help
      # ---------------------------------------------------------------------

      #
      # Get help for this object.
      #
      def self.help
        return 'No help found.'
      end

    end
  end
end
