# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A goo command: goo {verb} [words] [--options]. A command is a
# subclass that says what it is, for goo help, and overrides run:
#
#   class Build < Goo::Command
#     VERB = 'build'.freeze
#     SUMMARY = 'Build gems from source, and install them.'.freeze
#     USAGE = [ 'goo build {name}...', 'goo build all' ].freeze
#     NEEDS = [ :gloo_source ].freeze
#
# Then add it to Runner::COMMANDS.
#

module Goo
  class Command

    # The defaults; a command gives its own.
    USAGE = [].freeze
    DETAILS = nil

    # The options it takes, and what each does: { '--gem' => '…' }.
    OPTIONS = {}.freeze

    # The commands you would type without goo.
    EQUIVALENT = [].freeze

    # What it can't run without: keys of MISSING.
    NEEDS = [].freeze

    # Does it report what's wrong with goo.yml itself? Otherwise that's
    # said before the command runs.
    REPORTS_PROBLEMS = false

    # Does it take every word after the verb as it is, options and all?
    PASSES_ON = false

    # What to say when something a command needs is missing.
    MISSING = {
      gloo_source: 'the gloo source was not found. Run goo from its folder or one next to it, or set gloo_path in %s',
      libs_source: "the core libraries' source was not found. Run goo from its folder or one next to it, or set libs_path in %s"
    }.freeze

    #
    # Set up the command. context is the Runner: its output, config,
    # source and gems.
    #
    def initialize( context )
      @context = context
      @out = context.out
      @config = context.config
      @source = context.source
      @gems = context.gems
      @published = context.published
    end

    #
    # Check the command can run, then run it. Gives back the exit status.
    #
    def execute( words, options )
      check_options( options )
      check_needs
      status = run( words, options )
      return status.is_a?( Integer ) ? status : 0
    end

    #
    # Do what the command does. An Integer result is the exit status;
    # anything else means it went well.
    #
    def run( words, options )
      raise 'this method should be overriden'
    end

    #
    # Is the word the noun, singular or plural (lib or libs)?
    #
    def noun?( word, noun )
      return [ noun, "#{noun}s" ].include?( word )
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # An option the command doesn't have is an error.
    #
    def check_options( options )
      unknown = options - self.class::OPTIONS.keys
      return if unknown.empty?

      raise Error, "goo #{self.class::VERB} doesn't take #{unknown.join( ', ' )}. See: goo help #{self.class::VERB}"
    end

    #
    # Report everything the command needs that's missing.
    #
    def check_needs
      missing = self.class::NEEDS.reject { |need| have?( need ) }
      return if missing.empty?

      raise Error, missing.map { |need|
        "Could not run goo #{self.class::VERB}: #{format( MISSING.fetch( need ), @config.file )}."
      }.join( "\n" )
    end

    #
    # Is the thing a command needs there?
    #
    def have?( need )
      case need
      when :gloo_source then !@source.gloo.nil?
      when :libs_source then !@source.libs.nil?
      else raise ArgumentError, "unknown need: #{need}"
      end
    end

    #
    # Words the command has no use for are an error, so a mistyped
    # command isn't half done.
    #
    def no_more_words( words )
      return if words.empty?

      raise Error, "goo #{self.class::VERB} doesn't know what to do with: #{words.join( ' ' )}. " \
                   "See: goo help #{self.class::VERB}"
    end

  end
end
