# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Runs goo's commands: finds the one asked for, runs it, reports what
# went wrong, and gives back the exit status.
#

module Goo
  class Runner

    # The commands, in the order goo help lists them.
    COMMANDS = [
      Commands::Help,
      Commands::Version,
      Commands::Show,
      Commands::Build,
      Commands::Test,
      Commands::Run,
      Commands::Install,
      Commands::Update
    ].freeze

    # The exit status, as gloo's: went well, didn't, stopped by Ctrl-C.
    OK = 0
    FAILED = 1
    INTERRUPTED = 130

    # What people type at any command line, and the command it means.
    SWITCHES = { '--help' => 'help', '-h' => 'help', '--version' => 'version' }.freeze

    attr_reader :out, :config, :source, :gems, :published, :builder, :tester, :installer

    #
    # Set up goo. Tests give their own.
    #
    def initialize( out: Output.new, config: Config.new, source: nil,
                    gems: Gems.new, published: Published.new, builder: nil, tester: nil, installer: nil )
      @out = out
      @config = config
      @source = source || Source.new( config )
      @gems = gems
      @published = published
      @builder = builder || Builder.new( out, gems )
      @tester = tester || Tester.new( @source, gems, Launcher.new )
      @installer = installer || Installer.new( out, gems, published )
    end

    #
    # Run the command line's words. With none, show the help. Gives back
    # the exit status.
    #
    def run( argv )
      verb, *rest = argv.empty? ? [ Commands::Help::VERB ] : argv
      command = self.class.command_named( SWITCHES.fetch( verb, verb ) )
      @source.problems.each { |problem| @out.warn problem } unless command::REPORTS_PROBLEMS

      options, words = command::PASSES_ON ? [ [], rest ] : rest.partition { |word| word.start_with?( '--' ) }
      return command.new( self ).execute( words, options )
    rescue Error => e
      @out.error e.message
      return FAILED
    rescue Interrupt
      @out.warn 'Stopped by Ctrl-C'
      return INTERRUPTED
    end

    #
    # The command with the verb; an error if there's none.
    #
    def self.command_named( verb )
      command = COMMANDS.find { |c| c::VERB == verb }
      return command if command

      raise Error, "goo has no '#{verb}' command. For the list: goo help"
    end

  end
end
