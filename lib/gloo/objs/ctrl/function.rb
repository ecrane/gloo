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
      # Invoke the function, run the script and return the result.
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
      def invoke args
        @engine.log.debug "Invoking function: #{name}"

        set_params args if args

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
            'the result is returned.',
          :children => [
            'on_invoke (script) — Script to run when the function is invoked. Inside it, ^ is the function itself, so ^.params.x is a parameter and ^.result the result.',
            'after_invoke (optional script) — Script to run after the function has been invoked and before the value is returned. Can be used to clean up and reset the object state: what it does to it or ^.result doesn\'t change what the caller gets.',
            'params (container) — The collection of parameters to the function. The values passed in fill its children in order, by position: the first value goes into the first child, whatever its name. A parameter with no value passed in keeps the value it has: as written, or as left by the last call. To always start from the same default, put it back in after_invoke.',
            'result — The result of the function to return to the caller. Any type: [int] for a number, [string] for text, and so on.'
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
                  put ^.params.x and ^.params.y into ^.result
                params [container] :
                  x [int] :
                  y [int] :
                result [string] :
          EXAMPLES
        }
      end

    end
  end
end
