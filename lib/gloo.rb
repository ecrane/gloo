# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# Start the Engine.
#

# Look for all required dependencies.
path = File.dirname( File.absolute_path( __FILE__ ) )
require File.join( path, 'dependencies.rb' )

module Gloo

  #
  # Run gloo as the command, with the command line's arguments.
  # This is the only place that reads ARGV; an engine created
  # in code uses only the params it's given.
  #
  def self.run( argv = ARGV )
    use_utf8
    platform = Gloo::App::Platform.new
    context = Gloo::App::EngineContext.new(
      params_for( argv ), platform, Gloo::App::Log, nil )
    Gloo::App::Engine.new( context ).start
  end

  #
  # Take everything gloo reads (files, what commands show, what's typed)
  # as UTF-8, as gloo's own files are, whatever LANG says. Only for the
  # gloo command: this is for the whole process, so a Ruby program that
  # creates an engine keeps its own setting.
  #
  def self.use_utf8
    verbose = $VERBOSE
    $VERBOSE = nil # Ruby warns about a change to it with -w.
    Encoding.default_external = Encoding::UTF_8
  ensure
    $VERBOSE = verbose
  end

  #
  # Get the engine params for the given command line arguments, as UTF-8.
  # With no arguments, gloo runs in CLI mode.
  #
  def self.params_for( argv )
    params = argv.map { |arg| arg.dup.force_encoding( Encoding::UTF_8 ) }
    ( params << '--cli' ) if params.empty?
    return params
  end

end
