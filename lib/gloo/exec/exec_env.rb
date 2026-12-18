# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2020 Eric Crane.  All rights reserved.
#
# The execution environment.
# The current state of running scripts and messaging.
#

module Gloo
  module Exec
    class ExecEnv

      attr_accessor :verbs, :actions, :scripts, :here
      attr_reader :running_script

      # The file and line being loaded, if a file is being loaded.
      attr_accessor :load_location

      VERB_STACK = 'verbs'.freeze
      ACTION_STACK = 'actions'.freeze
      SCRIPT_STACK = 'scripts'.freeze
      HERE_STACK = 'here'.freeze

      #
      # Set up the execution environment.
      #
      def initialize( engine )
        @engine = engine
        @engine.log.debug 'exec env intialized...'
        @running_script = nil

        @verbs = Gloo::Exec::Stack.new( @engine, VERB_STACK )
        @actions = Gloo::Exec::Stack.new( @engine, ACTION_STACK )
        @scripts = Gloo::Exec::Stack.new( @engine, SCRIPT_STACK )
        @here = Gloo::Exec::Stack.new( @engine, HERE_STACK )
      end

      #
      # Where the line now running is, for error messages: the file and
      # line being loaded, or the running script and its line. While a
      # file is being read, a problem is in that file, even when a
      # script started the load.
      #
      def current_location
        return @load_location if @load_location
        return @running_script.location if @running_script

        return nil
      end

      #
      # Get the here object.
      #
      def here_obj
        return nil if @here.stack.empty?

        return @here.stack.last
      end

      #
      # Push a script onto the stack.
      #
      def push_script( script )
        @scripts.push script
        @running_script = script
        @here.push script.obj
      end

      #
      # Pop a script off the stack.
      #
      def pop_script
        @scripts.pop
        @running_script = @scripts.stack.last
        @here.pop
      end

      #
      # The size of each run stack, to put them back to later with
      # restore_depths.
      #
      def depths
        return [ @verbs.size, @actions.size, @scripts.size, @here.size ]
      end

      #
      # Put each run stack back to the size it had (see depths), and the
      # running script with it. Used after runaway recursion: Ruby can
      # run out of stack anywhere, even halfway through pushing or
      # popping a script, which leaves the stacks out of step.
      #
      def restore_depths( sizes )
        [ @verbs, @actions, @scripts, @here ].zip( sizes ).each do |stack, size|
          stack.truncate( size )
        end
        @running_script = @scripts.stack.last
      end

      #
      # Push an action onto the stack.
      #
      def push_action( action )
        @actions.push action
      end

      #
      # Pop an action off the stack.
      #
      def pop_action
        @actions.pop
      end

    end
  end
end
