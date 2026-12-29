# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What goo shows. In color at a terminal; plain text when the output
# goes to a file or another program, or when NO_COLOR is set.
#

module Goo
  class Output

    COLORS = { title: 34, name: 36, dim: 90, ok: 32, warn: 33, error: 31 }.freeze

    #
    # Set up output to the given streams.
    #
    def initialize( out = $stdout, err = $stderr )
      @out = out
      # Shown as it happens, even when it goes to a file or program.
      @out.sync = true
      @err = err
    end

    #
    # Show a line, or a blank line.
    #
    def show( text = '' )
      @out.puts text
    end

    #
    # Show a heading.
    #
    def title( text )
      show paint( text, :title )
    end

    #
    # Show rows of two columns, indented: a name, then what goes with it.
    #
    def rows( pairs )
      width = pairs.map { |name, _| name.to_s.length }.max.to_i
      pairs.each do |name, text|
        show "  #{paint( name.to_s.ljust( width ), :name )}  #{text}".rstrip
      end
    end

    #
    # Show rows of columns, lined up, under headings.
    #
    def table( headings, rows )
      widths = [ headings, *rows ].transpose.map { |column| column.map( &:length ).max }
      line = ->( cells ) { "  #{cells.zip( widths ).map { |c, w| c.ljust( w ) }.join( '  ' )}".rstrip }
      show paint( line.call( headings ), :dim )
      rows.each { |row| show line.call( row ) }
    end

    #
    # Report something that's probably not as meant. goo carries on.
    #
    def warn( text )
      @err.puts paint( text, :warn, @err )
    end

    #
    # Report something that couldn't be done.
    #
    def error( text )
      @err.puts paint( text, :error, @err )
    end

    #
    # The text in the color, if the stream it's for shows color.
    #
    def paint( text, color, stream = @out )
      return text unless color?( stream )

      return "\e[#{COLORS.fetch( color )}m#{text}\e[0m"
    end

    #
    # Does the stream show color?
    #
    def color?( stream )
      return stream.tty? && ENV[ 'NO_COLOR' ].to_s.empty? && ENV[ 'TERM' ] != 'dumb'
    end

  end
end
