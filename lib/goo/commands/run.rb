# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo run: run gloo from source, just as gloo runs the installed one.
#

module Goo
  module Commands
    class Run < Goo::Command

      VERB = 'run'.freeze
      SUMMARY = 'Run gloo, from source.'.freeze
      USAGE = [ 'goo run', 'goo run hello.gloo', 'goo run --app ~/gloo/app/notes' ].freeze
      DETAILS = <<~TEXT.freeze
        Everything after run is passed to gloo as it is. The libraries come
        from source too. To run the installed gloo, use gloo.
      TEXT
      EQUIVALENT = [ 'ruby lib/run.rb hello.gloo' ].freeze
      NEEDS = %i[gloo_source].freeze
      PASSES_ON = true

      #
      # Become gloo, unless it needs a gem that isn't installed.
      #
      def run( words, _options )
        tester = @context.tester
        lost = tester.missing_for_gloo
        unless lost.empty?
          raise Error, "Could not run gloo: #{lost.join( ', ' )} not installed. To see what to do: #{Goo.typed} show env"
        end

        tester.become_gloo( words )
      end

    end
  end
end
