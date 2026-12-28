# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# The Gloo Script Engine.
# The Engine aggregates all the elements needed to run gloo.
# The Engine runs the main event loop and delegates processing
# to the relevant element.
#

module Gloo
  module App
    class Engine

      # 
      # Constants for the name of the test library.
      # This is the short name as it would be used with the load verb.
      # 
      TEST_LIB_NAME = 'test'

      # Ctrl-C: what's shown, and the exit status after it (the shell
      # convention for a run stopped by SIGINT).
      INTERRUPTED_MSG = 'Stopped by Ctrl-C'.freeze
      QUIT_CUT_SHORT_MSG = 'Quit cut short by Ctrl-C'.freeze
      QUIT_HINT = "Use 'quit' to stop running gloo.".freeze
      INTERRUPTED_EXIT = 130

      # App mode: a command was given, and nothing in the app takes one.
      UNUSED_COMMAND_WARN = "The command '%s' wasn't run: no shell was started to run it.".freeze

      # How often script mode looks for timer ticks, in seconds.
      TIMER_WAIT = 0.05

      attr_reader :settings, :log, :running_app, :run_error_count, :turns, :clock
      attr_reader :args, :mode, :running, :platform,
                  :dictionary, :parser, :heap, :factory,
                  :ext_manager, :lib_manager
      attr_accessor :last_cmd, :persist_man, :event_manager,
                    :exec_env, :converter, :context_object

      #
      # Set up the engine with basic elements.
      #
      def initialize( context )
        @args = Args.new( self, context.params )
        @settings = Settings.new( self, context.user_root )

        # Platform (and its theme) needs to be ready before Log is
        # constructed - Log reads engine.theme, which reads through
        # to platform.theme, in its own initialize.
        @platform = context.platform
        @platform.theme = Gloo::App::Theme.new( @settings.theme )

        @log = context.log.new( self, @args.quiet? )
        @log.debug "log (class: #{@log.class.name}) in use ..."
        @log.debug "platform (class: #{@platform.class.name}) in use ..."

        # One script at a time (see Gloo::Exec::Turns). The prompt gives
        # the turn up while it waits for typed input.
        @turns = Gloo::Exec::Turns.new

        # The interpreter's clock, for timers (see Gloo::Exec::Clock).
        @clock = Gloo::Exec::Clock.new( @turns )
        if @platform.respond_to?( :prompt )
          @platform.prompt.turns = @turns
          @platform.prompt.on_idle = method( :run_queued )
        end

        @handling_exception = false
        @handling_error = false
        @run_error_count = 0
        @interrupted = false
        @interrupt_location = nil

        # Until an app object starts, the interpreter is the running app.
        @running_app = Gloo::App::RunningApp.interpreter( self )

        # Value changes are announced unless made inside without_sync.
        @quiet_sync = 0
        @in_app_start = false
        @log.debug 'engine intialized...'
      end

      #
      # Get the active theme. Platform is the single source of
      # truth for it (Prompt/Table only hold a @platform reference,
      # not an @engine one) - this just reads through to that,
      # rather than keeping a second ivar that could drift out of
      # sync if something reassigns platform.theme directly.
      #
      def theme
        return @platform.theme
      end

      #
      # Start the engine.
      # Load object and verb definitions and setup engine elements.
      #
      def start
        @log.debug 'starting the engine...'
        @log.debug Gloo::App::Info.display_title
        @mode = @args.detect_mode
        # Test output is the test results; errors go to the log only.
        @log.console_errors = false if @mode == Mode::TEST
        @running = true

        @dictionary = Gloo::Core::Dictionary.get( self )

        @parser = Gloo::Core::Parser.new( self )
        @heap = Gloo::Core::Heap.new( self )
        @factory = Gloo::Core::Factory.new( self )
        @persist_man = Gloo::Persist::PersistMan.new( self )
        @event_manager = Gloo::Core::EventManager.new( self )
        @ext_manager = Gloo::Plugin::ExtManager.new( self )
        @lib_manager = Gloo::Plugin::LibManager.new( self )

        @exec_env = Gloo::Exec::ExecEnv.new( self )
        @converter = Gloo::Convert::Converter.new( self )

        @log.info 'The gloo engine has started'
        run_mode
      end

      # 
      # Reset the engine state.
      # Clear out anything that needs clearing or resetting
      # to get the engine back to a clean state.
      #
      def reset_state
        stop_running_app
        # Starting over: no app has started yet (see RunningApp#log_code).
        @running_app = Gloo::App::RunningApp.interpreter( self )

        # No timer from before goes off after.
        @clock.clear
        @turns.clear_queue
        @heap = Gloo::Core::Heap.new( self )
        @persist_man = Gloo::Persist::PersistMan.new( self )
      end

      #
      # Reset the session as if in a new process: what reset_state does
      # (stop the app, a new empty heap), and then unload every library
      # and extension, except the pinned ones gloo loaded itself. The
      # test runner uses it between test files. The heap is emptied
      # first, so no object of a library's types is left to stop it.
      # (Plain unload and restart use reset_state, keeping libraries.)
      #
      def reset_session
        reset_state
        @lib_manager.unload_unpinned
        @ext_manager.unload_all
      end

      #
      # Restart the engine with the same settings
      # and the same mode (with files, etc).
      #
      def restart
        @log.info 'Restarting the engine...'
        reset_state
        run_mode
      end


      # ---------------------------------------------------------------------
      #    Run
      # ---------------------------------------------------------------------

      #
      # Run gloo in the selected mode.
      #
      def run_mode
        @log.info "Running gloo in #{@mode} mode"

        if @mode == Mode::VERSION
          run_version
        elsif @mode == Mode::SCRIPT
          run_files
        elsif @mode == Mode::EMBED
          run_keep_alive
        elsif @mode == Mode::APP
          @settings.override_project_path @args.app_path
          run
        elsif @mode == Mode::TEST
          run_test
        else
          run
        end
      end

      #
      # Run files specified on the CLI.
      # Then quit, with exit status 1 if anything went wrong at any
      # point in the run (see run_failed?), so that a calling shell
      # script can tell a bad run from a good one.
      #
      def run_files
        # Ctrl-C stops the run; at a terminal, stay at the gloo prompt
        # to look at what ran.
        finished = run_interruptible do
          load_files
          wait_for_timers
        end
        self.loop if !finished && interactive?
        quit
        exit( INTERRUPTED_EXIT ) if interrupted?
        exit( 1 ) if run_failed?
      end

      #
      # Script mode: while a timer is running, keep going, running its
      # ticks as they come due. Quits when no timer is left (an after
      # timer that has gone off, or timers that were stopped), or on
      # quit.
      #
      def wait_for_timers
        while @running && @clock.any?
          if @turns.queued?
            @turns.run_queued
          else
            sleep TIMER_WAIT
          end
        end
      end

      # 
      # Load all file specified in the CLI.
      # 
      def load_files
        @args.files.each { |f| @persist_man.load( f ) }
      end

      #
      # Run in gloo unit test mode.
      # Then quit, with exit status 1 if the run failed (see run_tests),
      # so a calling script or CI job can tell.
      #
      def run_test
        @log.debug 'Running in Test mode…'
        passed = false
        run_interruptible { passed = run_tests }
        @log.debug 'Tests complete.'
        quit
        exit( INTERRUPTED_EXIT ) if interrupted?
        exit( 1 ) unless passed
      end

      #
      # Load gloo-test and run the tests given on the command line.
      # True unless the run reports that it failed, or something went
      # wrong running it. An older gloo-test whose run doesn't report
      # counts as passed, as it always has.
      #
      def run_tests
        # Pinned: the runner needs it for the whole run, so a test can't
        # unload it, and a session reset between test files keeps it.
        @lib_manager.load_lib TEST_LIB_NAME, pinned: true
        return TestRunner.new( self, @args.files ).run != false
      rescue StandardError, ScriptError => ex
        handle_exception ex
        return false
      end

      #
      # Run in interactive mode.
      #
      def run
        @app_has_started = false
        started = run_interruptible do
          # Open default file(s)
          self.open_start_file

          # Open any files specifed in args
          load_files
        end
        warn_unused_command if started && !@app_has_started

        unless @mode == Mode::SCRIPT || @args.quiet? || @args.single_command?
          # Stopped by Ctrl-C with no one at a terminal: don't wait for input.
          self.loop if started || interactive?
        end

        quit
        exit( INTERRUPTED_EXIT ) if interrupted?
      end

      #
      # App mode: the words after the app folder are a command for the
      # app, and nothing in it runs them. Say so, rather than drop them.
      #
      def warn_unused_command
        return unless @mode == Mode::APP && @args.single_command?

        warn format( UNUSED_COMMAND_WARN, @args.command_tokens.join( ' ' ) )
      end

      #
      # Run in Embedded mode, which means we'll
      # start the engine, but wait for external inputs.
      #
      def run_keep_alive
        @log.debug 'Running in Embedded mode…'
      end

      #
      # Get the setting for the start_with file and open it.
      # In App mode, the configured start_with setting is ignored -
      # we always look for a start.gloo at the root of the app
      # (project_path was already overridden to the app path).
      #
      def open_start_file
        if @mode == Mode::APP
          @persist_man.load( 'start' )
          return
        end

        name = @settings.start_with
        return if name.blank?

        @persist_man.load( resolve_start_with( name ) )
      end

      #
      # Is the last command entered blank?
      #
      def last_cmd_blank?
        return true if @last_cmd.nil?
        return true if @last_cmd.strip.empty?

        return false
      end

      #
      # Prompt, Get input, process.
      #
      def loop
        load_history

        while @running
          begin
            @last_cmd = @platform.prompt.ask
          rescue Interrupt
            # Ctrl-C at the prompt: the line is dropped.
            interrupted_at_prompt( @platform.prompt.line_typed )
            next
          end
          # The end of input (Ctrl-D, or the end of piped input) quits.
          break end_of_input if @last_cmd.nil?

          # Saved before it runs, so a command that quits or is stopped
          # is kept too.
          save_to_history( @last_cmd )

          run_interruptible { run_typed_cmd }

          # Work that came due while the command ran (merged ticks),
          # unless the command was quit.
          run_queued if @running
        end
      end

      #
      # Run the command typed at the gloo > prompt.
      #
      def run_typed_cmd
        @at_prompt = true
        process_cmd
      ensure
        @at_prompt = false
      end

      #
      # Is a command typed at the gloo > prompt running? Not one from a
      # file, or from Ruby (process_cmd).
      #
      def at_prompt?
        return @at_prompt == true
      end

      #
      # Run the work that came due (timer ticks), each in its turn.
      # Ctrl-C stops it, like any run.
      #
      def run_queued
        run_interruptible { @turns.run_queued }
      end

      #
      # Process the command.
      #
      def process_cmd cmd=nil
        @last_cmd = cmd if cmd
        
        if last_cmd_blank?
          @platform.clear_screen
          return
        end

        begin
          @parser.run @last_cmd
        rescue StandardError, ScriptError => e
          handle_exception e
        end
      end

      #
      # The input has ended (Ctrl-D at an empty prompt, or the end of
      # piped input): stop, as quit does. At a terminal, end the
      # prompt's line first.
      #
      def end_of_input
        puts if interactive?
        stop_running
      end

      #
      # Request the engine to stop running (quit). Then gloo quits
      # through quit, once the prompt's loop or the script run ends.
      # An app object whose start is still running, because it blocks
      # while the app runs (a shell's prompt, wx's loop), is stopped now,
      # so its start returns and gloo can get there. One whose start has
      # returned (a web server) is stopped by quit, as usual.
      #
      def stop_running
        @running = false
        stop_running_app if @in_app_start && app_running?
      end

      #
      # Do any clean up and quit.
      #
      def quit
        begin
          # No tick runs while quitting.
          stop_timers

          if app_running?
            @log.debug 'stopping running app...'
            stop_running_app
          end

          @log.debug 'triggering on_quit events...'
          @event_manager.on_quit
        rescue Interrupt
          # Ctrl-C while quitting: stop quitting and leave now.
          @log.warn interrupt_msg( QUIT_CUT_SHORT_MSG )
          exit( INTERRUPTED_EXIT )
        end

        @log.info 'Gloo engine is quitting...'
      end

      #
      # Stop every timer: nothing scheduled, the clock's thread ended,
      # and nothing left waiting its turn.
      #
      def stop_timers
        @clock.clear
        @clock.stop
        @turns.clear_queue
      end


      # ---------------------------------------------------------------------
      #    Ctrl-C
      # ---------------------------------------------------------------------

      #
      # Run the block; if Ctrl-C stops it, say so and carry on. Returns
      # false if it was stopped.
      #
      def run_interruptible
        yield
        return true
      rescue Interrupt
        interrupted
        return false
      end

      #
      # Ctrl-C stopped something that was running. It isn't an error (no
      # on_error, not a failed run), but it's never silent: a warning,
      # with where it stopped. A later quit exits with 130.
      #
      def interrupted
        @interrupted = true
        @log.warn interrupt_msg( INTERRUPTED_MSG )
      end

      #
      # Ctrl-C at a prompt with nothing running: the line is dropped. If
      # nothing had been typed, say how to leave (the hint; nil for
      # none). A core library's own prompt (a shell, a menu) passes its
      # own hint.
      #
      def interrupted_at_prompt( line_typed, hint = QUIT_HINT )
        @interrupt_location = nil
        @log.show hint if hint && line_typed.to_s.empty?
      end

      #
      # Note where Ctrl-C stopped the run, the first (deepest) time it's
      # seen on its way up (see Runner).
      #
      def note_interrupt_location
        @interrupt_location ||= @exec_env&.current_location
      end

      #
      # Did Ctrl-C stop something during this run?
      #
      def interrupted?
        return @interrupted
      end

      #
      # Is someone at a terminal to type at a prompt?
      #
      def interactive?
        return $stdin.tty?
      end


      # ---------------------------------------------------------------------
      #    Running app within gloo
      # ---------------------------------------------------------------------

      #
      # Make the given app object the running app, and start it.
      #
      def start_running_app( obj )
        @running_app = Gloo::App::RunningApp.new( obj, self )

        # Said before it starts: a desktop app's start lasts as long as
        # the app does.
        warn_unused_command unless @app_has_started || @running_app.takes_command?
        @app_has_started = true

        # Your settings for the app override its defaults before it runs.
        # Quietly: there's nothing on screen to update yet, and the app
        # builds what it shows from the current values when it starts.
        without_sync { Gloo::App::AppSettings.new( self, @running_app.code ).apply }

        # Noted while start runs, so quit knows to stop it (see
        # stop_running).
        was_in_start = @in_app_start
        @in_app_start = true
        begin
          @running_app.start
        ensure
          @in_app_start = was_in_start
        end
      end

      #
      # Stop the running app object; the interpreter is the running app
      # again.
      #
      def stop_running_app
        app = @running_app
        @running_app = Gloo::App::RunningApp.interpreter( self, app&.log_code )
        app&.stop
      end

      #
      # Has an app object ([shell], [svr], [desktop]) started? False
      # while the interpreter is the running app.
      #
      def app_running?
        return @running_app.app?
      end

      #
      # Is the running app a web app, which can render pages?
      #
      def web_app_running?
        return @running_app.web?
      end


      # ---------------------------------------------------------------------
      #    Value changes
      # ---------------------------------------------------------------------

      #
      # An object's value changed (Obj#value=): tell the running app, so
      # a control showing the object can update. Not inside without_sync.
      #
      def value_changed( obj )
        return if @quiet_sync.positive?

        @running_app&.value_changed( obj )
      end

      #
      # Run the block with value changes made quietly, not announced: a
      # change that comes from a control (so it doesn't sync back to the
      # same control). Nests.
      #
      def without_sync
        @quiet_sync += 1
        yield
      ensure
        @quiet_sync -= 1
      end

      #
      # Are value changes being made quietly now?
      #
      def quiet_sync?
        return @quiet_sync.positive?
      end


      # ---------------------------------------------------------------------
      #    Helpers
      # ---------------------------------------------------------------------

      #
      # Show the version information and then quit.
      #
      def run_version
        @platform.show Info.full_version unless @args.quiet?
        quit
      end

      
      # ---------------------------------------------------------------------
      #    Error Handling
      # ---------------------------------------------------------------------

      #
      # Did the last command result in an error?
      #
      def error?
        return !@heap.error.value.nil?
      end

      #
      # Did anything go wrong since the engine started: an error or
      # a Ruby exception, whether or not on_error or on_exception
      # handled it? A handler reports, it doesn't undo the failure.
      # Warnings don't count.
      #
      def run_failed?
        return @run_error_count.positive?
      end

      #
      # Report an error.
      # Write it to the log and set the heap error value. Always logged;
      # runs the on_error script (if any) unless we're already inside
      # one, so a broken handler can't loop.
      #
      # Before the engine has started (eg. while start is still
      # validating the command line) there's no heap to hold the
      # error and nothing to handle it, so it is only logged.
      #
      # The location (where the failing line is: a script and line, or
      # a file and line while loading) is found automatically unless
      # given, and is logged in front of the message.
      #
      def err( msg, backtrace=nil, kind: Gloo::Core::Error::RUNTIME, location: nil )
        location ||= @exec_env&.current_location
        @log.error( location ? "#{location}: #{msg}" : msg )
        return unless @heap

        @run_error_count += 1
        @heap.error.set_to msg, kind, location

        return if @handling_error

        # The handler's own lines run as commands, which reset and clear
        # the error state; put it back afterward so the failed command
        # is still seen as failed.
        error = @heap.error
        value, count = error.value, error.error_count
        @handling_error = true
        begin
          @event_manager.on_error( msg, backtrace, kind, location )
        ensure
          @handling_error = false
          error.value = value
          error.error_count = count
          error.kind = kind
          error.location = location
        end
      end

      #
      # Report a syntax error: the command couldn't be understood
      # (eg. an unknown verb, or a required part of it is missing).
      #
      def syntax_err( msg, location: nil )
        err( msg, kind: Gloo::Core::Error::SYNTAX, location: location )
      end

      #
      # Report a warning: the command was done, but probably not the
      # way it was meant (eg. a value that isn't really an integer,
      # used as a best guess). Only logged, with the location in front
      # of the message: it doesn't set the error or run on_error.
      #
      def warn( msg )
        return if @warnings_off

        location = @exec_env&.current_location
        @log.warn( location ? "#{location}: #{msg}" : msg )
      end

      #
      # Run the block without logging warnings, for internal work that
      # repeats what was already warned about (eg. re-reading a value
      # just to compare it).
      #
      def without_warnings
        was_off = @warnings_off
        @warnings_off = true
        yield
      ensure
        @warnings_off = was_off
      end

      #
      # Log an exception.
      # This function does not log the full backtrace, but
      # does write part of it to the log.
      #
      def log_exception ex
        backtrace = format_backtrace( ex )
        @log.backtrace backtrace

        err( ex.message, backtrace)
      end

      #
      # Handle an unanticipated Ruby exception caught at one of the
      # engine's rescue points. Always logged; runs the on_exception
      # script (if any) unless we're already inside one, so a broken
      # handler can't loop.
      #
      def handle_exception ex
        backtrace = format_backtrace( ex )
        @log.error ex.message
        @log.backtrace backtrace
        @run_error_count += 1

        return if @handling_exception

        @handling_exception = true
        begin
          @event_manager.on_exception( ex.message, backtrace )
        ensure
          @handling_exception = false
        end
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Bring back the commands saved in earlier sessions, if the
      # save_history setting is on. Only at a terminal: piped input
      # neither reads nor writes the saved history.
      #
      def load_history
        history.load if interactive?
      end

      #
      # Save a command typed at the gloo prompt (see History). Only
      # these: not the answers to a script's questions, or what's typed
      # at the help shell or an app's own prompt.
      #
      def save_to_history( cmd )
        history.add( cmd ) if interactive?
      end

      #
      # The saved command history. One for the life of the engine, so a
      # restart (reload) doesn't load it a second time.
      #
      def history
        @history ||= Gloo::App::History.new( self )
      end

      #
      # The Ctrl-C message, with where it stopped if known; the location
      # is used once.
      #
      def interrupt_msg( msg )
        location = @interrupt_location
        @interrupt_location = nil
        return location ? "#{msg}: #{location}." : "#{msg}."
      end

      #
      # Resolve the start_with setting to a loadable name/path.
      # A bare filename (no directory separator) is resolved against
      # the config directory rather than the project path, and the
      # .gloo extension is assumed when not given.
      #
      def resolve_start_with( name )
        ext = @persist_man.file_ext
        name = "#{name}#{ext}" unless name.end_with?( ext )
        return name if name.include?( File::SEPARATOR )

        return File.join( @settings.config_path, name )
      end

      #
      # Get the stack trace as a string, truncating the middle if it's long.
      #
      def format_backtrace ex
        msg_lines = ex.backtrace
        if msg_lines.count > 27
          msg_lines = msg_lines[0..13] + [ '... truncated ...' ] + msg_lines[-13..-1]
        end
        return msg_lines.join( "\n" )
      end

    end
  end
end
