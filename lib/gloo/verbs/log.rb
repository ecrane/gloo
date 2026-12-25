# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2023 Eric Crane.  All rights reserved.
#
# Write to the standard (or error) gloo log.
#

module Gloo
  module Verbs
    class Log < Gloo::Core::Verb

      KEYWORD = 'log'.freeze
      KEYWORD_SHORT = 'log'.freeze
      AS = 'as'.freeze
      MISSING_LEVEL_ERR = 'Missing level after as.'.freeze

      #
      # Run the verb.
      #
      def run
        if @tokens.token_count > 1
          if is_clear_cmd?
            @engine.log.clear app_code
          else
            write_to_log
          end
        else
          @engine.log.debug ''
        end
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
      # Write to the specified logger.
      # 
      def write_to_log
        # A failed expression is still logged as far as it got, but it
        # is false.
        # The level, if any, follows the last as: log 'Started' as info.
        value, level_tokens = split_at_last_word( @tokens.params, AS )
        value = drop_dangling_word( value, AS, MISSING_LEVEL_ERR ) unless level_tokens
        result, ok = evaluate_expr( value )
        level = log_level_specified( level_tokens )
        @engine.log.write_app app_code, result, level
        @engine.heap.it.set_to( ok ? result : false )
      end

      #
      # The code of the app whose own files a log statement writes to:
      # the running app's, once an app object has started, until gloo
      # quits. Nil before that, so lines logged while the app loads go
      # to gloo's files.
      #
      def app_code
        return @engine.running_app.log_code
      end

      # 
      # Is this a clear logs command?
      # 
      def is_clear_cmd?      
        return true if ( ( @tokens.token_count == 2 ) && 
          ( @tokens.params.first == 'clear' ) )
          
        return false
      end

      #
      # The level given after as: a level name (info), or an object or
      # expression that works out to one. Debug if none was given, or
      # it isn't a level.
      #
      def log_level_specified( level_tokens )
        if level_tokens
          word = level_tokens.first
          return word if level_tokens.length == 1 && Gloo::App::Log.is_level?( word )

          level = Gloo::Expr::Expression.new( @engine, level_tokens ).evaluate
          return level if Gloo::App::Log.is_level? level
        end

        # Lastly, it's just debug
        return Gloo::App::Log::LEVELS[0]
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
          :description => 'Write to the standard gloo log, or to the gloo error log. ' \
            "In a running app with a code, write to the app's own log files instead.",
          :syntax => [ 'log {target}', 'log {target} as {level}' ],
          :parameters => [
            '{target} — The message that will be written to the log. ' \
              'The target might be the path to an object, a literal or ' \
              'an expression to be evaluated.',
            '{level} — Optional, after as: debug, info, warn or error, ' \
              'or an object holding one. If not given, the message is ' \
              'written at the debug level. as is the level only as a ' \
              'word on its own, outside quotes and groups.'
          ],
          :result => 'The message is written to the log at the ' \
            'specified level. It will contain the log message. If the ' \
            'expression fails, the error is reported and what was ' \
            'worked out so far is still logged, but it is false. A ' \
            'level that can\'t be worked out falls back to debug.',
          :errors => [
            "#{MISSING_LEVEL_ERR} — as was written with no level after " \
              'it (syntax error). The message is still logged, at debug.'
          ],
          :notes => "Use `log clear` from the CLI to clear out both the " \
            "standard log and the error log. Once an app with a code " \
            "has started, it clears the app's own two files instead, and " \
            "leaves gloo's alone.\n\n" \
            "> log clear\n\n" \
            "Once an app object (a gloo-cli shell, for one) has started, " \
            "log writes to the app's own files, named by its code: " \
            "{code}.log, and {code}.error.log for warnings and errors, " \
            "next to gloo's, until gloo quits (on_stop and on_quit " \
            "included). Everything else gloo logs, and anything " \
            "logged before the app starts, stays in gloo.log and " \
            "error.log. A log with no level is debug, so like gloo's own " \
            "debug lines it's written only when the debug setting is on; " \
            "give it a level, log 'started' as info, to always write it. " \
            "See Application, Logging.",
          :examples => <<~EXAMPLES.strip
            #
            # Show multiple messages in loggers
            #

            log [can] :
              level [string] : info
              msg [string] : info from var
              on_load [script] :
                log "debug implicit"
                log "debug explicit" as debug
                log "info" as info
                log "warn" as warn
                log "error" as error
                log log.msg as log.level
          EXAMPLES
        }
      end

    end
  end
end
