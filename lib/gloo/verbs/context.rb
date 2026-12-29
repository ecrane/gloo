# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# Set the current context pointer, for the running script or the prompt.
# Alternatively if no value is provided, just show the context.
#

module Gloo
  module Verbs
    class Context < Gloo::Core::Verb

      KEYWORD = 'context'.freeze
      KEYWORD_SHORT = '@'.freeze

      #
      # Run the verb.
      #
      def run
        return unless take_evaluated_arg

        return show_context unless @tokens.token_count > 1
        return unless set_context

        # Confirmed at the prompt; a script isn't asking to see it.
        show_context unless @engine.exec_env.running_script
      end

      #
      # Show the current context.
      #
      def show_context
        @engine.log.show "Context: #{@engine.heap.context}"
      end

      #
      # Get the Verb's keyword.
      #
      def self.keyword
        return KEYWORD
      end

      #
      # Get the Verb's keyword shortcut.
      #
      def self.keyword_shortcut
        return KEYWORD_SHORT
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Set the context to the given path, worked out in full now: what
      # ^ and @. mean here isn't what they'd mean where it's used.
      # Returns true if it was set.
      #
      def set_context
        pn = Gloo::Core::Pn.new( @engine, @tokens.second )
        pn.expand_refs
        return not_found if relative?( pn )

        @engine.heap.context = pn
        @engine.heap.it.set_to pn.src
        @engine.log.debug "Context set to #{pn}"
        return true
      end

      #
      # Is the path still relative, so there was nothing for its ^ to be
      # measured from (at the prompt, or above the root)?
      #
      def relative?( pn )
        return Gloo::Core::Here.includes_here_ref?( pn.elements )
      end

      #
      # Report that the path given is nowhere. The context is unchanged.
      #
      def not_found
        @engine.err Gloo::Core::NotFound.object( @tokens.second )
        @engine.heap.it.set_to false
        return false
      end

      # ---------------------------------------------------------------------
      #    Verb Documentation
      # ---------------------------------------------------------------------

      #
      # Get the verb's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'Set the context, a place to work from: a path ' \
            'that starts with @. starts there. With no path, show the ' \
            'context. The context carries forward into what a script ' \
            'runs, but not back: a script starts with the context of ' \
            'the script that ran it, and if it sets the context, that ' \
            'lasts until it ends. The script that ran it still has its own.',
          :syntax => [ 'context', 'context {path.to.new.context}', 'context ( {expression} )' ],
          :parameters => [
            '{path.to.new.context} — Optional. The path to the new ' \
              'context, or root for the top level. A path that starts ' \
              'with ^ or @. is worked out in full now.',
            '( {expression} ) — Instead of a literal path, an expression ' \
              'in parentheses: it is worked out and its value is used as ' \
              'the path to the new context.'
          ],
          :result => 'When a path is given, the context is set, and it ' \
            'is the full path. At the prompt, the new context is shown ' \
            'too; in a script, nothing is shown. With no path, the ' \
            'context is shown and it is not changed.',
          :errors => [
            "Object '{path}' was not found. — The path starts with ^, " \
              'but there is nothing there for it to start from (at the ' \
              'prompt, or above the top level). The context is not changed.'
          ],
          :notes => 'Functions, events (such as on_unload) and the do ' \
            'script of a loop are scripts too, and work the same way. A ' \
            'context set at the prompt stays until it is changed there; ' \
            "scripts start with it, but can't change it.\n\n" \
            "Only @. uses the context. A name without it still starts " \
            "from the top level.\n\n" \
            "The context can be set to an object that doesn't exist " \
            "yet. Using it before the object exists is an error.\n\n" \
            "CLI Example:\n" \
            "> context\n" \
            "  Context: root\n\n" \
            "> context my.object.path\n" \
            "  Context: my.object.path\n\n" \
            "> context root\n" \
            "  Context: root",
          :examples => <<~EXAMPLES.strip
            app [can] :
              on_load [script] :
                context library.emma
                show @.title              # Emma
                run app.helper
                show @.title              # Emma: helper didn't change it

              helper [script] :
                show @.title              # Emma: from on_load
                context library.dune
                show @.title              # Dune

            library [can] :
              emma [can] :
                title [string] : Emma
              dune [can] :
                title [string] : Dune

            # The path can be worked out:
            > context ( 'library.' 'emma' )
          EXAMPLES
        }
      end

    end
  end
end
