# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2024 Eric Crane.  All rights reserved.
#
# A Function that can be invoked inline in a script.
# It is also used as a helper for web pages.
#

module Gloo
  module Objs
    class Function < Gloo::Core::Obj

      KEYWORD = 'function'.freeze
      KEYWORD_SHORT = 'ƒ'.freeze

      # Events
      ON_INVOKE = 'on_invoke'.freeze
      AFTER_INVOKE = 'after_invoke'.freeze

      # Parameters to the function invocation.
      PARAMS = 'params'.freeze

      # Return Value or container of objects
      RESULT = 'result'.freeze

      # A function that can call itself: each call runs in a copy of the
      # function, its frame, in this container.
      RECURSIVE = 'recursive'.freeze
      FRAMES = 'frames'.freeze
      MAX_FRAMES = 100

      NOT_RECURSIVE_ERR = 'Could not invoke %s: it is already running and is not recursive.'.freeze
      TOO_DEEP_ERR = "Could not invoke %s: recursion is deeper than #{MAX_FRAMES} calls.".freeze


      #
      # The name of the object type.
      #
      def self.typename
        return KEYWORD
      end

      #
      # The short name of the object type.
      #
      def self.short_typename
        return KEYWORD_SHORT
      end

      #
      # Set the value with any necessary type conversions.
      #
      def set_value( new_value )
        self.value = new_value.to_s
      end

      #
      # Set the value as an array.
      #
      def set_array_value( arr )
        self.value = arr
      end

      #
      # Does this object support multi-line values?
      # Initially only true for scripts.
      #
      def multiline_value?
        return false
      end

      # 
      # Get the result, the return value or container of objects.
      # 
      def result
        # TODO: what does it look like to return objects?
        # if return_any is a container with children, return the container
        return find_child_value RESULT
      end

      #
      # Get the params hash from the child object.
      # Returns nil if there is none.
      #
      def params_hash
        params_can = find_child PARAMS
        return nil unless params_can

        h = {}
        params_can.children.each do |o|
          h[ o.name ] = o.value
        end

        return h
      end


      # ---------------------------------------------------------------------
      #    Children
      # ---------------------------------------------------------------------

      #
      # Does this object have children to add when an object
      # is created in interactive mode?
      # This does not apply during obj load, etc.
      #
      def add_children_on_create?
        return true
      end

      #
      # Add children to this object.
      # This is used by containers to add children needed
      # for default configurations.
      #
      def add_default_children
        fac = @engine.factory

        fac.create_can PARAMS, self
        fac.create_script ON_INVOKE, '', self
        fac.create_untyped RESULT, '', self
      end


      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Get a list of message names that this object receives.
      #
      def self.messages
        return super + [ 'invoke' ]
      end

      #
      # Send the object the invoke message.
      # Invoke the function and return the result.
      #
      def msg_invoke
        return invoke( nil )
      end


      # ---------------------------------------------------------------------
      #    Events
      # ---------------------------------------------------------------------

      #
      # Run the on invoke script if there is one.
      #
      def run_on_invoke
        o = find_child ON_INVOKE
        return unless o

        Gloo::Exec::Dispatch.message( @engine, 'run', o )
      end

      #
      # Run the after invoke script if there is one.
      #
      def run_after_invoke
        o = find_child AFTER_INVOKE
        return unless o

        Gloo::Exec::Dispatch.message( @engine, 'run', o )
      end


      # ---------------------------------------------------------------------
      #    Messages
      # ---------------------------------------------------------------------

      #
      # Invoke the function and return the result. The args fill the
      # params, by position.
      #
      # A recursive function runs in a frame of its own. Any other can't
      # be invoked again until it has finished: the inner call would
      # overwrite the params and result the outer one is still using.
      # Invoking a frame (^ in one) invokes the function it's a copy of.
      #
      def invoke args
        func = frame_of
        return func.invoke( args ) if func
        return invoke_in_frame( args ) if recursive?
        return refuse( NOT_RECURSIVE_ERR ) if @running

        @engine.log.debug "Invoking function: #{name}"
        begin
          @running = true
          set_params args if args
          return perform
        ensure
          @running = false
        end
      end

      #
      # Can the function be invoked while it's running?
      #
      def recursive?
        return Gloo::Objs::Boolean.coerse_to_bool( find_child_value( RECURSIVE ) ) == true
      end

      #
      # The function this is a frame of, or nil if it isn't a frame.
      #
      def frame_of
        return nil unless parent&.holds_copies? && parent.name == FRAMES

        return parent.parent
      end

      #
      # The function couldn't be invoked: report it, and it is false.
      #
      def refuse( msg )
        @engine.err format( msg, pn )
        @engine.heap.it.set_to false
        return nil
      end

      #
      # Invoke the function in a frame: a copy of it as it is now, named
      # by its depth. The frame goes when the call ends, however it
      # ends. When the outermost ends, its params and result are kept in
      # the function, as they would be if it weren't recursive.
      #
      def invoke_in_frame( args )
        frames = Gloo::Core::Copies.new( @engine, self, FRAMES )
        depth = frames.all.size + 1
        return refuse( TOO_DEEP_ERR ) if depth > MAX_FRAMES

        frame = frames.make( name: depth.to_s )
        unless frame
          @engine.heap.it.set_to false
          return nil
        end

        begin
          @engine.log.debug "Invoking function: #{name}, frame #{depth}"
          frame.set_params args if args
          return frame.perform
        ensure
          keep_values_of( frame ) if depth == 1
          frames.remove( frame )
        end
      end

      #
      # Take the params and result from a frame.
      #
      def keep_values_of( frame )
        [ PARAMS, RESULT ].each do |child|
          from = frame.children.find { |c| c.name.casecmp?( child ) }
          to = children.find { |c| c.name.casecmp?( child ) }
          keep_value( from, to ) if from && to
        end
      end

      #
      # Give an object the value of its copy: an array gets the copy's
      # items, a container each child's value.
      #
      def keep_value( from, to )
        return keep_items( from, to ) if to.appends_children?

        to.value = Gloo::Core::Obj.copy_value( from.value ) unless to.value == from.value
        from.children.each do |child|
          mine = to.children.find { |c| c.name.casecmp?( child.name ) }
          mine ? keep_value( child, mine ) : to.add_child( child.copy )
        end
      end

      #
      # Give an array the items of its copy.
      #
      def keep_items( from, to )
        to.changing_list do
          to.children.dup.each { |item| @engine.heap.unload( item ) }
          from.children.each { |item| to.add_child( item.copy ) }
        end
      end

      private :refuse, :invoke_in_frame, :keep_values_of, :keep_value, :keep_items

      #
      # Run the function's scripts and return the result, as it was
      # before after_invoke.
      #
      # If on_invoke itself hits an error, there is no reliable
      # result, so it is set to false (like any other command that
      # would set it and fails), and the engine is left in an error
      # state (@engine.heap.error).
      #
      # The caller finds the result in it as it was before
      # after_invoke, whatever that script does; after_invoke can see
      # it there too.
      #
      def perform
        @engine.heap.error.start_tracking
        run_on_invoke
        failed = @engine.heap.error.error_count.positive?

        if failed
          @engine.heap.it.set_to false
          run_after_invoke
          @engine.heap.it.set_to false
          return nil
        end

        if @engine.web_app_running? && @engine.running_app.obj.embedded_renderer
          return_value = @engine.running_app.obj.embedded_renderer.render result, params_hash
        else
          return_value = result
        end
        @engine.heap.it.set_to return_value
        run_after_invoke
        @engine.heap.it.set_to return_value

        return return_value
      end

      # 
      # Set parameters from the arguments given, by position. A param
      # with no argument keeps the value it has.
      # 
      def set_params args
        params = find_child PARAMS
        return unless params

        args.each_with_index do |arg, i|
          param = params.children[i]
          param.value = arg if param
        end
      end

      # ---------------------------------------------------------------------
      #    Object Documentation
      # ---------------------------------------------------------------------

      #
      # Get the object's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'Define a function that will be performed ' \
            'somewhere else. When the function is invoked, the ' \
            'parameter values are set, the on_invoke script is run, the ' \
            'result is determined, the after_invoke script is run, and ' \
            'the result is returned. It can call itself if its recursive ' \
            'child is true.',
          :children => [
            'on_invoke (script) — Script to run when the function is invoked. Inside it, ^ is the function itself, so ^.params.x is a parameter and ^.result the result.',
            'after_invoke (optional script) — Script to run after the function has been invoked and before the value is returned. Can be used to clean up and reset the object state: what it does to it or ^.result doesn\'t change what the caller gets.',
            'params (container) — The collection of parameters to the function. The values passed in fill its children in order, by position: the first value goes into the first child, whatever its name. A parameter with no value passed in keeps the value it has: as written, or as left by the last call. To always start from the same default, put it back in after_invoke.',
            'recursive (optional boolean) — Can the function be invoked again before it has finished, by itself or by something it runs? When true, each call runs in a copy of the function (its frame), with its own params and result: ^ is the frame, ^^ what the function is in, and a full path to the function means the function itself, shared by every call. When the first call ends, its params and result are kept in the function. Up to 100 calls deep. Without it, a second call while the first is running is an error.',
            'result — The result of the function to return to the caller. Any type: [int] for a number, [string] for text, and so on. In on_invoke, return {value} puts the value here and ends the function.'
          ],
          :messages => [
            'invoke — Invoke the function, set it and return the result. The function result is put into it as well as being returned to the caller. If on_invoke hits an error, there is no result: it is false, and after_invoke still runs.'
          ],
          :examples => <<~EXAMPLES.strip
            #
            # Function examples
            #

            functions [can] :

              name [string] : Jasper

              on_load [script] :
                show 'running function examples' in white

                invoke functions.greet ^.name
                show it

                invoke functions.add 3 4
                show it

                show 'done' in white

              #
              # Say hi to person (name)
              #
              greet [ƒ] :
                on_invoke [script] :
                  put 'Hi, ' + ^.params.name into ^.result
                params [container] :
                  name [string] : none
                result [string] :

              #
              # Add 2 numbers
              #
              add [ƒ] :
                on_invoke [script] :
                  return ^.params.x + ^.params.y
                params [container] :
                  x [int] :
                  y [int] :
                result [string] :

              #
              # A function that calls itself: 5 gives 120
              #
              factorial [ƒ] :
                recursive [bool] : true
                params [container] :
                  n [int] :
                on_invoke [script] :
                  if ^.params.n < 2 then put 1 into ^.result
                  if ^.params.n > 1 then put ^.params.n * ~>( ^^.factorial ( ^.params.n - 1 ) ) into ^.result
                result [int] :
          EXAMPLES
        }
      end

    end
  end
end
