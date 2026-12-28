# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo update: bring the installed gloo gems up to date.
#

module Goo
  module Commands
    class Update < Goo::Command

      VERB = 'update'.freeze
      SUMMARY = 'Update the installed gloo gems to the newest published.'.freeze
      USAGE = [ 'goo update', 'goo update --dry-run' ].freeze
      DETAILS = <<~TEXT.freeze
        Updates gloo and the core libraries that are installed; it doesn't add
        any. One that's newer than the published version, because it was built
        from source, is left alone. The old versions stay installed; gem cleanup
        removes them.
      TEXT
      OPTIONS = { '--dry-run' => 'Only show what would be updated.' }.freeze
      EQUIVALENT = [ 'gem update gloo gloo-web' ].freeze

      #
      # Update what's installed, or with --dry-run show what would be.
      #
      def run( words, options )
        no_more_words( words )
        names = [ ( 'gloo' if @gems.installed( 'gloo' ) ), *@gems.installed_libraries ].compact
        raise Error, 'Nothing to update: no gloo gems are installed. To install them: goo install all' if names.empty?

        installer = @context.installer
        steps = installer.plan( names )
        return installer.install( steps ) ? 0 : 1 if options.empty?

        installer.show( steps, %w[installed published] ) { |step| [ step.published, step.why || 'would be updated' ] }
        @out.show
        @out.show 'Nothing was changed.'
      end

    end
  end
end
