# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo build: build gems from source, and install them here.
#

module Goo
  module Commands
    class Build < Goo::Command

      VERB = 'build'.freeze
      SUMMARY = 'Build gloo or its libraries from source, and install them.'.freeze
      USAGE = [ 'goo build', 'goo build gloo', 'goo build web md', 'goo build required', 'goo build all' ].freeze
      DETAILS = <<~TEXT.freeze
        With no name, it builds the project you're in: gloo, or a library.
        required is what gloo's own tests need: gloo, test (which runs them) and yaml
        (the example library they load).

        The gems have what's in the source folders now, committed or not. They
        go only on this machine; nothing is published. Other gems they need are
        installed from RubyGems, and so is what the unit tests need.
        Nothing is written in the source folders.
      TEXT
      EQUIVALENT = [ 'gem build gloo-web.gemspec', 'gem install gloo-web-1.10.gem' ].freeze

      ALL = 'all'.freeze
      REQUIRED = 'required'.freeze
      GLOO = 'gloo'.freeze

      #
      # Set up with the builder, and the libraries there are.
      #
      def initialize( context )
        super
        @builder = context.builder
        @libraries = Libraries.new( @source, @gems )
      end

      #
      # Build what was named, or the project you're in. The exit status is 1 if anything couldn't
      # be built.
      #
      def run( words, _options )
        items = words.empty? ? [ current ] : chosen( words )
        check( items )
        warn_about( items )
        results = @builder.build( items )
        tools = @builder.install_tools
        show_results( results )
        @out.error tools if tools
        return tools.nil? && results.all?( &:built ) ? 0 : 1
      end


      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # The project the current folder is in: gloo, or a library. It has
      # to be in the source goo is using, which goo.yml can say is
      # somewhere else.
      #
      def current
        dir = @source.project
        raise Error, "Build what? This folder isn't in gloo or a library. Name one, such as web, or use required or all." unless dir

        item = known.find { |i| File.realpath( File.dirname( i.file ) ) == File.realpath( dir ) }
        return item if item

        raise Error, "Could not build #{dir}: it isn't the source goo is using. For that: goo version"
      end

      #
      # Everything there's source for.
      #
      def known
        return @known ||= [ @libraries.gloo, *@libraries.all ].select( &:file )
      end

      #
      # The libraries named, or with all, those this Ruby can run.
      # Everything wrong with the names is reported at once.
      #
      def chosen( words )
        if words == [ ALL ]
          too_new, usable = known.partition { |item| !item.runs_here }
          too_new.each { |item| @out.show "Leaving out #{item.name}: it needs Ruby #{item.spec.required_ruby_version}." }
          raise Error, "Could not build: #{missing_source}." if usable.empty? || missing_source

          return usable
        end

        names = words.flat_map { |word| word == REQUIRED ? Libraries::REQUIRED : Libraries.full_name( word ) }.uniq
        unknown = names - known.map( &:name )
        return known.select { |item| names.include?( item.name ) } if unknown.empty?

        raise Error, "Could not build: there's no source for #{unknown.join( ', ' )}. " \
                     "There is for: #{known.map { |i| short_name( i.name ) }.join( ', ' )}."
      end

      #
      # Which source isn't there, or nil if both are.
      #
      def missing_source
        lost = [ ( 'gloo' unless @source.gloo ), ( 'the core libraries' unless @source.libs ) ].compact
        return lost.empty? ? nil : "the source of #{lost.join( ' and ' )} was not found (see goo show env)"
      end

      #
      # Report everything that would stop a build, before any is started.
      #
      def check( items )
        problems = items.map do |item|
          if item.broken?
            "#{item.file} can't be read."
          elsif !item.runs_here
            "#{item.name} needs Ruby #{item.spec.required_ruby_version}, and this is #{RUBY_VERSION}."
          end
        end
        problems.compact!
        raise Error, [ 'Nothing was built:', *problems ].join( "\n  " ) unless problems.empty?
      end

      #
      # Say what's probably not meant: files a gem would be missing, and
      # a newer gem already installed, which gloo would go on using.
      #
      def warn_about( items )
        items.each do |item|
          unless item.name == GLOO
            left_out = Builder.left_out( item )
            @out.warn "#{item.name}'s gemspec doesn't list #{left_out.join( ', ' )}, so the gem won't have it." if left_out.any?
          end
          next unless item.installed && item.installed > item.spec.version

          @out.warn "#{item.name} #{item.installed} is installed, newer than the source (#{item.spec.version}), " \
                    "and will still be the one used."
        end
      end

      #
      # Show each library's version before and after, or what went wrong.
      #
      def show_results( results )
        @out.show
        @out.table( [ '', 'before', 'now', '' ], results.map do |result|
          before = ( result.item.installed || '-' ).to_s
          now = result.built ? result.item.spec.version.to_s : before
          [ result.item.name, before, now, result.built ? '' : "NOT BUILT: #{result.why}" ]
        end )
      end

      #
      # The name without gloo-.
      #
      def short_name( name )
        return name.delete_prefix( Gems::PREFIX )
      end

    end
  end
end
