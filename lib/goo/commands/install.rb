# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo install: install the published gems.
#

module Goo
  module Commands
    class Install < Goo::Command

      VERB = 'install'.freeze
      SUMMARY = 'Install gloo or its libraries, as published.'.freeze
      USAGE = [ 'goo install web', 'goo install web md', 'goo install all' ].freeze
      DETAILS = <<~TEXT.freeze
        Installs the newest version on RubyGems that this Ruby can run, with
        the other gems it needs. all is gloo and every core library. One that's
        installed and up to date, or newer than the published one, is left
        alone. To install from source, use goo build.
      TEXT
      EQUIVALENT = [ 'gem install gloo-web' ].freeze

      ALL = 'all'.freeze

      #
      # Install what was named. The exit status is 1 if anything named
      # couldn't be installed. With all, one that isn't published or needs
      # a newer Ruby is only left out.
      #
      def run( words, _options )
        raise Error, 'Install what? Name a library, such as web, or use all. To install from source: goo build' if words.empty?

        everything = words == [ ALL ]
        names = everything ? Libraries.new( @source, @gems ).published_names : words.map { |word| Libraries.full_name( word ) }.uniq
        steps = @context.installer.plan( names )
        check( steps ) unless everything
        return @context.installer.install( steps ) ? 0 : 1
      end


      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # Report everything named that can't be installed, before any is.
      #
      def check( steps )
        problems = steps.reject( &:published ).map { |step| "#{step.name}: #{step.why}" }
        raise Error, [ 'Nothing was installed:', *problems ].join( "\n  " ) unless problems.empty?
      end

    end
  end
end
