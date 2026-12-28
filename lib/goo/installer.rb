# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Installs published gems: works out what there is to do for each, does
# it, and shows how it went. For goo install and goo update.
#

module Goo
  class Installer

    #
    # What to do about one gem: its name, the version installed and the
    # one published for this Ruby (each nil if there's none), and why it
    # isn't being installed (nil if it is).
    #
    Step = Struct.new( :name, :installed, :published, :why )

    UP_TO_DATE = 'up to date'.freeze

    #
    # Set up. Tests give their own command (see Builder).
    #
    def initialize( out, gems, published, command = nil )
      @out = out
      @gems = gems
      @published = published
      @command = command || GemCommand.method( :run )
    end

    #
    # A step for each gem, in the order they need each other. An error if
    # RubyGems can't be asked.
    #
    def plan( names )
      offers = @published.offers( names )
      raise Error, 'Could not ask RubyGems what is published, so nothing was installed. Is there a network connection?' unless offers

      return Builder.sorted( names ).map do |name|
        installed = @gems.installed( name )
        Step.new( name, installed, offers[ name ]&.version, why_not( installed, offers[ name ] ) )
      end
    end

    #
    # Install what the steps say, and show the result. One that fails
    # doesn't stop the others. Did everything work?
    #
    def install( steps )
      failed = steps.reject( &:why ).reject { |step| install_one( step ) }
      show( steps ) do |step|
        next [ step.installed, "NOT INSTALLED: gem couldn't install it" ] if failed.include?( step )

        step.why ? [ step.installed, step.why ] : [ step.published, '' ]
      end
      return failed.empty?
    end

    #
    # Show a table of the steps. The block gives what goes in the last two
    # columns: a version and a remark.
    #
    def show( steps, columns = %w[before now] )
      @out.show
      @out.table( [ '', *columns, '' ], steps.map do |step|
        version, remark = yield step
        [ step.name, ( step.installed || '-' ).to_s, ( version || '-' ).to_s, remark ]
      end )
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # Why the gem isn't to be installed, or nil if it is.
    #
    def why_not( installed, offer )
      return 'not published' unless offer
      return "needs Ruby #{offer.ruby}" unless offer.version
      return nil if installed.nil? || installed < offer.version

      return installed == offer.version ? UP_TO_DATE : "newer than the published #{offer.version}: left alone"
    end

    #
    # Install one, at the version that was planned. The gem command's
    # output is shown only if it fails. Did it work?
    #
    def install_one( step )
      @out.show "Installing #{step.name} #{step.published}..."
      worked, log = @command.call( [ 'install', '--no-document', "#{step.name}:#{step.published}" ], Dir.pwd )
      @out.warn log unless worked
      return worked
    end

  end
end
