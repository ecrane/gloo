# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo show env: is this machine ready for gloo development?
# goo show libs: each library's versions.
#

module Goo
  module Commands
    class Show < Goo::Command

      VERB = 'show'.freeze
      SUMMARY = 'Show whether this machine is ready (env), or the libraries (libs).'.freeze
      USAGE = [ 'goo show env', 'goo show libs' ].freeze
      DETAILS = <<~TEXT.freeze
        env checks Ruby, the gems, the source, the gloo home and the terminal,
        and says how to fix what's wrong. It changes nothing.

        libs lists gloo and each library: the version installed, the one in the
        source, and the newest on RubyGems.
      TEXT
      EQUIVALENT = [ 'gem list gloo', 'gem outdated' ].freeze
      REPORTS_PROBLEMS = true

      # How each state of a check is shown.
      STATES = { EnvReport::OK => [ 'ok', :ok ],
                 EnvReport::NOTE => [ 'note', :dim ],
                 EnvReport::FIX => [ 'fix', :error ] }.freeze

      NONE = '-'.freeze
      HEADINGS = [ '', 'installed', 'source', 'published', '' ].freeze
      NO_NETWORK = "RubyGems couldn't be reached, so the published versions aren't shown.".freeze

      #
      # Show what was asked for.
      #
      def run( words, _options )
        what, *extra = words
        no_more_words( extra )
        return show_env if what == 'env'
        return show_libs if noun?( what, 'lib' )

        raise Error, what ? "goo can't show '#{what}'. It shows env or libs." : 'Show what? env or libs.'
      end


      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # Show the checks, then what to do. The exit status is 1 if there's
      # anything to fix.
      #
      def show_env
        report = EnvReport.new( @config, @source, @gems )
        width = report.sections.values.flatten.map { |c| c.name.length }.max
        report.sections.each do |heading, checks|
          @out.title heading
          checks.each { |check| show_check( check, width ) }
          @out.show
        end

        fixes = report.fixes
        if fixes.empty?
          @out.show 'Ready for gloo development.'
          return 0
        end

        @out.title 'To do'
        fixes.each { |fix| @out.show "  #{fix}" }
        return 1
      end

      #
      # Show one check, on a line.
      #
      def show_check( check, width )
        word, color = STATES.fetch( check.state )
        @out.show "  #{@out.paint( word.ljust( 4 ), color )}  #{check.name.ljust( width )}  #{check.found}"
      end

      #
      # Show gloo and each library, with its versions.
      #
      def show_libs
        libraries = Libraries.new( @source, @gems )
        items = [ libraries.gloo, *libraries.all ]
        published = @published.newest( items.map( &:name ) )

        @out.table( HEADINGS, items.map { |item| lib_row( item, published ) } )
        @out.show "\nThe libraries' source was not found; these are the installed ones." unless @source.libs
        @out.warn "\n#{NO_NETWORK}" unless published
      end

      #
      # The row for a library.
      #
      def lib_row( item, published )
        source = item.spec&.version
        newest = published ? published[ item.name ] : nil
        return [ item.name, item.installed || NONE, source || NONE,
                 published ? newest || NONE : '?', remark( item, source, newest ) ].map( &:to_s )
      end

      #
      # What there is to say about a library's versions.
      #
      def remark( item, source, newest )
        return "its gemspec can't be read" if item.broken?
        return "needs Ruby #{item.spec.required_ruby_version}" unless item.runs_here
        return nil if item.installed.nil?
        return 'a newer one is published' if newest && newest > item.installed
        return 'the source is newer' if source && source > item.installed

        return nil
      end

    end
  end
end
