# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo version: which goo, gloo and Ruby these are, and the source
# folders goo works on.
#

module Goo
  module Commands
    class Version < Goo::Command

      VERB = 'version'.freeze
      SUMMARY = 'Show the versions, and where the source is.'.freeze
      USAGE = [ 'goo version' ].freeze
      EQUIVALENT = [ 'gloo --version', 'gem list gloo' ].freeze

      NOT_FOUND = 'not found'.freeze
      NOT_INSTALLED = 'not installed'.freeze

      #
      # Show the versions and the source folders.
      #
      def run( words, _options )
        no_more_words( words )

        @out.rows( [
          [ 'goo', "#{Goo.version}  #{@out.paint( running_from, :dim )}" ],
          [ 'gloo gem', installed_gloo ],
          [ 'Ruby', RUBY_VERSION ]
        ] )
        @out.show
        @out.title 'Source'
        @out.rows( [
          [ 'gloo', gloo_source ],
          [ 'libraries', @source.libs || NOT_FOUND ],
          [ 'extensions', @source.extensions || NOT_FOUND ]
        ] )
      end


      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # Is this goo the installed one, or a source folder's?
      #
      def running_from
        return Source.gloo?( Goo::ROOT ) ? "from source, #{Goo::ROOT}" : 'installed'
      end

      #
      # The newest installed gloo gem's version.
      #
      def installed_gloo
        return ( @gems.installed( 'gloo' ) || NOT_INSTALLED ).to_s
      end

      #
      # The gloo source folder, with its version.
      #
      def gloo_source
        dir = @source.gloo
        return NOT_FOUND unless dir

        file = File.join( dir, 'lib', 'VERSION' )
        return dir unless File.file?( file )

        return "#{dir}  #{@out.paint( File.read( file ).strip, :dim )}"
      end

    end
  end
end
