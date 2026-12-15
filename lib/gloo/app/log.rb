# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# Application Logging wrapper.
#
require 'active_support'
require 'colorize'
require 'colorized_string'

module Gloo
  module App
    class Log

      DEBUG = 'debug'.freeze
      INFO = 'info'.freeze
      WARN = 'warn'.freeze
      ERROR = 'error'.freeze
      LEVELS = [ DEBUG, INFO, WARN, ERROR ].freeze

      CLEARED = "\n\n --- Log files cleared. --- \n\n".freeze

      LOG_FILE = 'gloo.log'.freeze
      ERROR_FILE = 'error.log'.freeze

      # An app's own files, named by its code: what its log statements
      # write (see write_app).
      APP_LOG_FILE = '%s.log'.freeze
      APP_ERROR_FILE = '%s.error.log'.freeze

      attr_accessor :quiet

      # When false, errors and warnings go to the log files only, not
      # to the console (eg. while running tests, where the output is
      # the test results).
      attr_accessor :console_errors

      # How many errors and warnings have been logged (since the log was
      # created, or since reset_counts). A test runner uses these to
      # summarize what was logged during the run.
      attr_reader :error_count, :warning_count
      attr_reader :logger

      # ---------------------------------------------------------------------
      #    Initialization
      # ---------------------------------------------------------------------

      #
      # Set up a logger.
      # If quiet is true, then message are written to the log
      # but not to the console.
      #
      def initialize( engine, quiet = true )
        @engine = engine
        @quiet = quiet
        @console_errors = true
        reset_counts
        @debug = engine.settings.debug
        @theme = engine.theme
        # An app's loggers, by code: [ messages, errors and warnings ].
        @app_loggers = {}

        create_loggers

        debug 'log intialized...'
      end

      #
      # Create the default [file] logger. Any made before are closed
      # first, so their files aren't left open.
      #
      def create_loggers
        [ @logger, @error ].compact.each( &:close )
        @logger = Logger.new( log_file )
        @logger.level = Logger::DEBUG

        @error = Logger.new( err_file )
        @error.level = Logger::WARN
      end

      # ---------------------------------------------------------------------
      #    Files
      # ---------------------------------------------------------------------

      #
      # Get the log file.
      #
      def log_file
        return File.join( @engine.settings.log_path, LOG_FILE )
      end

      #
      # Get the error log file.
      #
      def err_file
        return File.join( @engine.settings.log_path, ERROR_FILE )
      end

      #
      # An app's log file, named by its code.
      #
      def app_log_file( code )
        return File.join( @engine.settings.log_path, format( APP_LOG_FILE, safe_code( code ) ) )
      end

      #
      # An app's error log file, named by its code.
      #
      def app_err_file( code )
        return File.join( @engine.settings.log_path, format( APP_ERROR_FILE, safe_code( code ) ) )
      end

      # ---------------------------------------------------------------------
      #    Static Helpers
      # ---------------------------------------------------------------------

      #
      # Does the given str represent a logging level?
      #
      def self.is_level?( str )
        return false unless str.is_a? String

        return LEVELS.include? str.strip.downcase
      end

      # ---------------------------------------------------------------------
      #    Log file clearing
      # ---------------------------------------------------------------------

      #
      # Clear the log files: the app's own when its code is given (gloo's
      # are left alone), otherwise gloo's.
      #
      def clear( code = nil )
        if code.to_s.strip.empty?
          File.write( log_file, CLEARED )
          File.write( err_file, CLEARED )
          create_loggers
        else
          File.write( app_log_file( code ), CLEARED )
          File.write( app_err_file( code ), CLEARED )
          # Closed, not just dropped: made again the next time it logs.
          @app_loggers.delete( safe_code( code ) )&.each( &:close )
        end
      end

      # ---------------------------------------------------------------------
      #    Standard Output
      # ---------------------------------------------------------------------

      #
      # Show a message unless we're in quite mode.
      #
      def show( msg, color = nil )
        return if @quiet

        if color
          puts ColorizedString[ msg ].colorize( color.to_sym )
        else
          puts msg
        end
      end

      # ---------------------------------------------------------------------
      #    Logging functions
      # ---------------------------------------------------------------------

      #
      # Write to the specified level.
      #
      def write( msg, level )
        if level == DEBUG
          debug msg
        elsif level == INFO
          info msg
        elsif level == WARN
          warn msg
        elsif level == ERROR
          error msg
        end
      end

      #
      # Write an app's own log message (the log verb, while an app with
      # a code is running) to the app's files: every level to
      # {code}.log, warnings and errors to {code}.error.log too, as gloo
      # does with its own. Shown and counted as gloo's are. With no
      # code, it goes to gloo's files.
      #
      def write_app( code, msg, level )
        return write( msg, level ) if code.to_s.strip.empty?

        log, err = app_loggers( code )
        case level
        when DEBUG
          log.debug msg if @debug
        when INFO
          log.info msg
        when WARN
          @warning_count += 1
          log.warn msg
          err.warn msg
          $stderr.puts @theme.warn( msg ) if errors_to_console?
        when ERROR
          @error_count += 1
          log.error msg
          err.error msg
          $stderr.puts @theme.error( msg ) if errors_to_console?
        end
      end

      #
      # Write a debug message to the log.
      #
      def debug( msg )
        return unless @debug

        @logger.debug msg
      end

      #
      # Write an information message to the log.
      #
      def info( msg )
        @logger.info msg
        # puts msg.blue unless @quiet
      end

      #
      # Write a warning message to the log.
      # Also write to the console (on stderr, like errors) unless quiet.
      #
      def warn( msg )
        @warning_count += 1
        @logger.warn msg
        @error.warn msg
        $stderr.puts @theme.warn( msg ) if errors_to_console?
      end

      #
      # Write an error message to the log and set the error
      # in the engine's data heap.
      # Also write to the console (on stderr) unless quiet.
      #
      def error( msg, ex = nil, engine = nil )
        @error_count += 1
        engine&.heap&.error&.set_to( msg ) if engine
        @logger.error msg
        @error.error msg
        if ex
          @error.error ex.message
          @error.error ex.backtrace
          if errors_to_console?
            $stderr.puts @theme.error( msg )
            $stderr.puts @theme.error( ex.message )
            $stderr.puts ex.backtrace
          end
        elsif errors_to_console?
          $stderr.puts @theme.error( msg )
        end
      end

      #
      # Write a backtrace for an error that was (or is about to be)
      # logged. It's part of that error, so it isn't counted again.
      #
      def backtrace( text )
        @logger.error text
        @error.error text
        $stderr.puts @theme.error( text ) if errors_to_console?
      end

      #
      # Start counting errors and warnings from zero.
      #
      def reset_counts
        @error_count = 0
        @warning_count = 0
      end

      #
      # Should errors and warnings also be written to the console?
      #
      def errors_to_console?
        return !@quiet && @console_errors
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # The app's loggers, made the first time it logs:
      # [ messages, errors and warnings ].
      #
      def app_loggers( code )
        key = safe_code( code )
        @app_loggers[ key ] ||= begin
          log = Logger.new( app_log_file( code ) )
          log.level = Logger::DEBUG
          err = Logger.new( app_err_file( code ) )
          err.level = Logger::WARN
          [ log, err ]
        end
        return @app_loggers[ key ]
      end

      #
      # The code as part of a file name (see AppObj.file_code).
      #
      def safe_code( code )
        return Gloo::Core::AppObj.file_code( code )
      end

    end
  end
end
