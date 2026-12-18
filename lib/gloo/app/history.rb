# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The saved history of commands typed at the gloo prompt, kept from one
# session to the next when the save_history setting is on. When it's
# off, nothing here reads or writes the file.
#
# The file is UTF-8 text, one command per line, oldest first, readable
# only by its owner. Each command is saved as it's entered, and the
# file is trimmed to history_size when it's loaded.
#
# There are no duplicates: a command entered again moves to the end,
# both in the file and in the session's history.
#
# A problem with the file is a warning, once, and gloo carries on
# without saving: history never stops gloo from running.
#
require 'reline'

module Gloo
  module App
    class History

      FILE_MODE = 0o600
      FILE_WARN = "Command history won't be saved: %s".freeze

      #
      # Set up the history for the engine.
      #
      def initialize( engine )
        @engine = engine
        @loaded = false
        @failed = false
      end

      #
      # Put the saved commands into Reline's history, so the up arrow
      # and Ctrl-R find them. They go before anything already typed in
      # this session (an answer to a question in the start file).
      # Duplicates and commands over history_size are taken out of the
      # file. Only the first call does anything.
      #
      def load
        return unless enabled?
        return if @loaded

        @loaded = true
        guard do
          lines = read
          kept = unique( lines ).last( size )
          rewrite( kept ) if kept != lines
          prepend( kept )
        end
      end

      #
      # Save a command just entered, and take out any earlier copy of
      # it. Not written to the file: a blank line, a command that starts
      # with a space (to keep a secret out of the file), or one of more
      # than one line.
      #
      def add( cmd )
        return unless @engine.settings.save_history

        line = utf8( cmd.to_s ).chomp
        return if line.strip.empty?

        remove_earlier_from_session( line )
        return if @failed || line.start_with?( ' ' ) || line.include?( "\n" )

        guard { save( line ) }
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      #
      # Is saving on, and has nothing gone wrong with the file?
      #
      def enabled?
        return @engine.settings.save_history && !@failed
      end

      #
      # The history file's path.
      #
      def file
        return @engine.settings.history_file
      end

      #
      # How many commands to keep.
      #
      def size
        return @engine.settings.history_size
      end

      #
      # Run a block that uses the file. If it fails, warn, and leave
      # the file alone from then on.
      #
      def guard
        yield
      rescue SystemCallError, IOError => e
        @failed = true
        @engine.warn format( FILE_WARN, e.message )
      end

      #
      # The saved commands, oldest first. None if there's no file yet.
      #
      def read
        return [] unless File.exist?( file )

        lines = File.readlines( file, mode: 'rb' ).map { |l| utf8( l ).chomp }
        return lines.reject { |l| l.strip.empty? }
      end

      #
      # The lines without duplicates. Of two the same, the later one
      # stays, where it is.
      #
      def unique( lines )
        return lines.reverse.uniq.reverse
      end

      #
      # Make the line the newest in the file: added to the end, or,
      # if it's already somewhere in the file, moved there.
      #
      def save( line )
        lines = read
        return if lines.last == line
        return append( line ) unless lines.include?( line )

        rewrite( lines - [ line ] + [ line ] )
      end

      #
      # Reline has already added the line just entered to its history:
      # remove the copies before it.
      #
      def remove_earlier_from_session( line )
        lines = Reline::HISTORY.to_a
        same = lines.each_index.select { |i| utf8( lines[ i ] ) == line }
        same[ 0...-1 ].reverse_each { |i| Reline::HISTORY.delete_at( i ) }
      end

      #
      # The text as UTF-8, whatever encoding it arrived in (it depends
      # on the locale). Bytes that aren't UTF-8 are replaced.
      #
      def utf8( text )
        return text.dup.force_encoding( Encoding::UTF_8 ).scrub
      end

      #
      # Add one line to the end of the file.
      #
      def append( line )
        flags = File::WRONLY | File::APPEND | File::CREAT
        File.open( file, flags, FILE_MODE ) do |f|
          f.binmode
          f.write( "#{line}\n" )
        end
      end

      #
      # Replace the file with the given lines. Written beside it and
      # then renamed, so it's never left half written. A file that's a
      # link stays one.
      #
      def rewrite( lines )
        target = File.realpath( file )
        tmp = "#{target}.#{Process.pid}.tmp"
        begin
          File.open( tmp, File::WRONLY | File::CREAT | File::TRUNC, FILE_MODE ) do |f|
            f.binmode
            lines.each { |l| f.write( "#{l}\n" ) }
          end
          File.rename( tmp, target )
        ensure
          File.delete( tmp ) if File.exist?( tmp )
        end
      end

      #
      # Put the lines at the start of Reline's history, without
      # duplicates. Added with push, which converts them for the
      # terminal and keeps to any limit set for Reline (history-size
      # in .inputrc).
      #
      def prepend( lines )
        session = Reline::HISTORY.to_a
        all = unique( lines + session.map { |l| utf8( l ) } )
        Reline::HISTORY.clear
        Reline::HISTORY.push( *all )
      end

    end
  end
end
