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

        # What to do when no script in an object is running, by object.
        @waiting = {}.compare_by_identity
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
      # Push a script onto the stack. It starts with the context of
      # whatever is running it: another script, or the prompt.
      #
      def push_script( script )
        script.context = @engine.heap.context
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
        run_waiting
      end

      #
      # Do the block once no script in the object is running: now, if
      # none is. Asked again for the same object while waiting, it's
      # still done once.
      #
      def when_not_running( obj, &block )
        return block.call unless running_in?( obj )

        @waiting[ obj ] ||= block
      end

      #
      # Is the object waiting for its scripts to finish (see
      # when_not_running)?
      #
      def leaving?( obj )
        return @waiting.key?( obj )
      end

      #
      # Is a script that's in the object running?
      #
      def running_in?( obj )
        return @scripts.stack.any? do |script|
          o = script.obj
          o = o.parent until o.nil? || o.equal?( obj )
          o
        end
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
        run_waiting
      end

      #
      # A script has finished: do what was waiting for it.
      #
      def run_waiting
        return if @waiting.empty?

        ready = @waiting.reject { |obj, _block| running_in?( obj ) }
        ready.each_key { |obj| @waiting.delete( obj ) }
        ready.each_value( &:call )
      end
      private :run_waiting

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
