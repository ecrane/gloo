# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo's settings, from goo.yml in the gloo home's config folder. All
# optional: they say where the source is when goo can't find it by
# looking, or finds the wrong copy.
#
#   goo:
#     gloo_path: ~/dev/gloo
#     libs_path: ~/dev/gloo_core_libraries
#     extensions_path: ~/gloo/extensions
#
# goo only reads the file. A path it saved itself would go out of date
# unnoticed, and goo would then work on the wrong copy of the source.
#
# Not Gloo::App::Settings: making one creates the gloo home and gloo.yml
# when they're missing.
#

require 'yaml'

module Goo
  class Config

    FILE_NAME = 'goo.yml'.freeze
    SECTION = 'goo'.freeze

    attr_reader :gloo_home, :problem

    #
    # Read the settings. If the file can't be read there are none, and
    # problem says why.
    #
    def initialize( gloo_home = File.join( Dir.home, 'gloo' ) )
      @gloo_home = gloo_home
      @problem = nil
      @settings = read
    end

    #
    # The settings file. It may not exist.
    #
    def file
      return File.join( @gloo_home, 'config', FILE_NAME )
    end

    #
    # The folder given for the setting (eg. 'gloo_path'), in full, or
    # nil if it isn't set.
    #
    def path( name )
      value = @settings[ name ].to_s.strip
      return nil if value.empty?

      return File.expand_path( value )
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # Read the goo section of the file: a hash, empty if there's none.
    #
    def read
      return {} unless File.exist?( file )

      data = YAML.safe_load( File.read( file, encoding: 'UTF-8' ) )
      return {} if data.nil?

      section = data.is_a?( Hash ) ? data.fetch( SECTION, {} ) || {} : nil
      return section if section.is_a?( Hash )

      return unreadable( "it needs a '#{SECTION}:' section with settings in it" )
    rescue SystemCallError, Psych::Exception => e
      return unreadable( e.message )
    end

    #
    # Note why the file can't be used, and carry on without settings.
    #
    def unreadable( why )
      @problem = "Could not use #{file}: #{why}."
      return {}
    end

  end
end
