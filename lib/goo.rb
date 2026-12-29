# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo, the developer tool for gloo: set up, build, test and run gloo
# from source.
#
# It has to work before gloo or any gem is installed, so nothing under
# lib/goo uses gloo's own classes, or any gem: only Ruby's standard
# library. (And it isn't under lib/gloo, or every gloo program would
# load it.)
#

require_relative 'goo/app/error'
require_relative 'goo/app/output'
require_relative 'goo/app/launcher'
require_relative 'goo/app/command'

require_relative 'goo/gems/gems'
require_relative 'goo/gems/published'
require_relative 'goo/gems/gem_command'
require_relative 'goo/gems/builder'
require_relative 'goo/gems/installer'

require_relative 'goo/projects/libraries'
require_relative 'goo/projects/project'
require_relative 'goo/projects/projects'
require_relative 'goo/projects/tester'

# After gems and projects: the env report's lists come from them.
require_relative 'goo/env/config'
require_relative 'goo/env/source'
require_relative 'goo/env/terminal'
require_relative 'goo/env/env_report'

require_relative 'goo/commands/help'
require_relative 'goo/commands/version'
require_relative 'goo/commands/show'
require_relative 'goo/commands/build'
require_relative 'goo/commands/test'
require_relative 'goo/commands/run'
require_relative 'goo/commands/install'
require_relative 'goo/commands/update'

# Last: it lists the commands.
require_relative 'goo/app/runner'

module Goo

  # The folder this copy of goo is in: a gloo source folder, or the
  # installed gem.
  ROOT = File.expand_path( '..', __dir__ ).freeze

  #
  # Run goo as the command, with the command line's arguments. Gives
  # back the exit status.
  #
  def self.run( argv = ARGV )
    return Runner.new.run( argv )
  end

  #
  # What to type to run this goo: goo, or for a source folder's copy,
  # ruby and its path as it was given.
  #
  def self.typed
    return Source.gloo?( ROOT ) ? "ruby #{$PROGRAM_NAME}" : 'goo'
  end

  #
  # The version: gloo's, as goo is part of the gloo gem.
  #
  def self.version
    return File.read( File.join( ROOT, 'lib', 'VERSION' ) ).strip
  end

end
