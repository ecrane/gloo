# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# A dictionary of Objects and Verbs.
#
require 'singleton'

module Gloo
  module Core
    class Dictionary

      include Singleton

      attr_reader :verbs, :objs, :keywords

      #
      # Set up the object dictionary.
      #
      def initialize
        @verbs = {}
        @objs = {}
        @verb_references = []
        @obj_references = []
        @keywords = []
      end

      #
      # Get the singleton Dictionary and Initialize
      # if this is the first time.
      # The engine is optional -- verbs/objects self-register at class
      # load time, before any engine (and its log) exists. When an
      # engine is given, it's used to report a duplicate-registration
      # error; without one, duplicates are just silently skipped.
      #
      def self.get( engine=nil )
        o = Gloo::Core::Dictionary.instance
        o.init( engine ) if o.verbs.count == 0
        return o
      end

      #
      # Register a verb.
      #
      def register_verb( subclass )
        @verb_references << subclass
      end

      #
      # Register an object type.
      #
      def register_obj( subclass )
        @obj_references << subclass
      end

      #
      # Initialize verbs and objects in the dictionary.
      #
      def init( engine=nil )
        init_verbs( engine )
        init_objs( engine )
      end

      #
      # Is the given word an object type?
      #
      def obj?( word )
        return false unless word

        return @objs.key?( word.downcase )
      end

      #
      # Find the object type by name.
      #
      def find_obj( word )
        return nil unless word
        return nil unless obj?( word )

        return @objs[ word.downcase ]
      end

      #
      # Is the given word a verb?
      #
      def verb?( word )
        return false unless word

        return @verbs.key?( word.downcase )
      end

      #
      # Find the verb by name.
      #
      def find_verb( verb )
        return nil unless verb
        return nil unless verb?( verb )

        return @verbs[ verb.downcase ]
      end

      #
      # Get the object types that are registered now, sorted. Built
      # from the same table find_obj uses (one entry per type, though
      # it's there under its name and its shortcut), so a type that
      # was unregistered, eg. by unloading its library, isn't listed.
      #
      def get_obj_types
        return @objs.values.uniq.sort { |a, b| a.typename <=> b.typename }
      end

      #
      # Get the verbs that are registered now, sorted. Built from the
      # same table find_verb uses, one entry per verb, so a verb that
      # was unregistered isn't listed.
      #
      def get_verbs
        return @verbs.values.uniq.sort { |a, b| a.keyword <=> b.keyword }
      end

      #
      # Lookup the keyword by name or shortcut.
      # Return the keyword (name) or nil if it is not found.
      #
      def lookup_keyword( key )
        v = find_verb key
        return v.keyword if v

        o = find_obj key
        return o.typename if o

        return nil
      end

      #
      # Show a list of all keywords.
      # This includes verbs and objects, names and shortcuts.
      #
      def show_keywords
        str = +''  # +'' : a string that can be added to
        @keywords.sort.each_with_index do |k, i|
          str << k.ljust( 20, ' ' )
          if ( ( i + 1 ) % 6 ).zero?
            puts str
            str = +''
          end
        end
      end

      
      # ---------------------------------------------------------------------
      #    Register after start up
      # ---------------------------------------------------------------------

      #
      # Register a verb after start up.
      #
      def register_verb_post_start( verb_class, engine=nil )
        add_verb verb_class, engine
      end

      #
      # Register an object type after start up.
      #
      def register_obj_post_start( obj_class, engine=nil )
        add_object obj_class, engine
      end

      #
      # Un-Register a verb.
      #
      def unregister_verb( verb_class )
        [ verb_class.keyword, verb_class.keyword_shortcut ].each do |key|
          # Only this class's own entry: if another class won the
          # keyword (a duplicate at registration), it stays.
          next unless @verbs[ key ] == verb_class

          @verbs.delete( key )
          @keywords.delete( key )
        end
      end

      #
      # Un-Register an object.
      #
      def unregister_obj( obj_class )
        [ obj_class.typename, obj_class.short_typename ].each do |key|
          # Only this class's own entry: if another class won the
          # name (a duplicate at registration), it stays.
          next unless @objs[ key ] == obj_class

          @objs.delete( key )
          @keywords.delete( key )
        end
      end


      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # Add a keyword to the keyword list.
      # Report an error if the keyword is already in the list.
      #
      def add_key( keyword )
        if @keywords.include?( keyword )
          return
        end

        @keywords << keyword
      end

      #
      # Init the list of objects.
      #
      def init_objs( engine=nil )
        @obj_references.each do |o|
          add_object o, engine
        end
      end

      #
      # Init the list of verbs.
      #
      def init_verbs( engine=nil )
        @verb_references.each do |v|
          add_verb v, engine
        end
      end

      #
      # Add an object to the dictionary.
      # The engine is optional and is only used to report a
      # duplicate-registration error -- when it's not given (e.g.
      # self-registration at class load time), duplicates are just
      # silently skipped.
      #
      def add_object( obj, engine=nil )
        # Make sure it hasn't already been registered
        if ( @objs.key?(obj.typename) || @objs.key?(obj.short_typename) )
          engine&.err "duplicate object type '#{obj.typename}' or '#{obj.short_typename}'"
          return
        end

        @objs[ obj.typename ] = obj
        @objs[ obj.short_typename ] = obj
        add_key obj.typename
        add_key obj.short_typename if obj.typename != obj.short_typename
      end

      #
      # Add a verb to the dictionary.
      # The engine is optional -- see add_object.
      #
      def add_verb( verb, engine=nil )
        # Make sure it hasn't already been registered
        if ( verb?( verb.keyword ) || verb?( verb.keyword_shortcut ) )
          engine&.err "duplicate verb keyword '#{verb.keyword}' or '#{verb.keyword_shortcut}'"
          return
        end

        @verbs[ verb.keyword ] = verb
        @verbs[ verb.keyword_shortcut ] = verb
        add_key verb.keyword
        add_key verb.keyword_shortcut if verb.keyword != verb.keyword_shortcut
      end

    end
  end
end
