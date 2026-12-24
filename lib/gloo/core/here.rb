# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2020 Eric Crane.  All rights reserved.
#
# Here helper class,
# used to resolve relative referencing.
#
#   ^.x, ^^.x   up one parent per ^ from where it's written
#   ^[type].x   up to the nearest object of that type, from where it's
#               written (eg. ^[document])
#
# Written in a script, that's the running script. Written in an alias's
# value, it's the alias, whatever script (if any) is running.
#
# Going up from a copy of an object lands on the parent of what it's a
# copy of (Obj#up, Copies).
#

module Gloo
  module Core
    class Here

      HERE = '^'.freeze

      # ^[type]: the nearest object of a type (name or short name).
      NEAREST_OF_TYPE = /\A\^\[\s*([^\]\s]+)\s*\]\z/
      NEAREST_OPEN = '^['.freeze
      BAD_NEAREST_ERR = "'%s' isn't a ^[type] reference: it needs a type and a closing ], eg. ^[can].".freeze

      #
      # Does the pathname start with here reference?
      #
      def self.includes_here_ref?( elements )
        return elements.first&.start_with?( HERE )
      end

      #
      # Expand here reference if present: from the alias it's written
      # in, or the running script.
      #
      def self.expand_here( engine, pn )
        target = pn.written_in || engine.exec_env.here_obj
        # Outside a running script there's nothing for ^ to be
        # relative to; leave the path as is, so the lookup finds nothing.
        return unless target

        here = pn.elements.first
        remainder = pn.elements[ 1..-1 ].join( '.' )

        type = nearest_type( here )
        if type
          # An alias never means itself: that's a path to nowhere.
          target = target.up if pn.written_in
          target = nearest_of_type( target, type )
        elsif malformed_nearest?( here )
          # Not climbed one parent per character: the lookup finds
          # nothing. The command reports it (Tokens#syntax_problem).
          return
        else
          here.length.times { target = target&.up }
        end
        return unless target

        full_path = join( target.pn, remainder )
        pn.set_to full_path
      end

      #
      # Does the element start like a ^[type] reference but isn't one
      # (^[can with no ], ^[], ^[a b])?
      #
      def self.malformed_nearest?( element )
        return element.start_with?( NEAREST_OPEN ) && nearest_type( element ).nil?
      end

      #
      # The type named in a ^[type] reference, downcased, or nil if the
      # element isn't one.
      #
      def self.nearest_type( element )
        match = NEAREST_OF_TYPE.match( element )
        return match ? match[ 1 ].downcase : nil
      end

      #
      # The nearest object of the given type: the object itself, then
      # its parents. Nil if none is.
      #
      def self.nearest_of_type( obj, type )
        while obj
          return obj if of_type?( obj, type )

          obj = obj.up
        end
        return nil
      end

      #
      # Is the object of the given type (its type's name or short name,
      # as written in a declaration)?
      #
      def self.of_type?( obj, type )
        klass = obj.class
        return false unless klass.respond_to?( :typename )

        short = klass.respond_to?( :short_typename ) ? klass.short_typename : nil
        names = [ klass.typename, short ].compact.map { |n| n.to_s.downcase }
        return names.include?( type )
      end

      #
      # The full path: the object's path, then the rest. The root's
      # path is empty, and a reference to the object itself has no rest.
      #
      def self.join( path, remainder )
        return Pn::ROOT if path.empty? && remainder.empty?
        return remainder if path.empty?
        return path if remainder.empty?

        return "#{path}.#{remainder}"
      end

    end
  end
end
