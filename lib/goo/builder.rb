# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Builds gems from source and installs them on this machine.
#
# Each is built in a scratch copy, so nothing is written in the source
# folders. The copy leaves .git behind: gloo's gemspec packs the files
# git knows about, and without git, what's on disc. So the gem has
# changed and new files in it, with nothing to stage first.
#

require 'fileutils'
require 'tmpdir'

module Goo
  class Builder

    # Built first, in this order: gloo, what every gloo test needs, and
    # what the database libraries need. Then the rest, by name.
    FIRST = %w[gloo gloo-test gloo-db].freeze

    # Files a gemspec leaves out on purpose: it reads the version itself.
    NOT_PACKED = %w[lib/VERSION lib/VERSION_NOTES].freeze

    # What running the unit tests needs, installed along the way.
    TOOLS = %w[rake minitest minitest-mock].freeze

    #
    # What came of one build: the library (Libraries::Item), whether it
    # was installed, and if not, why.
    #
    Result = Struct.new( :item, :built, :why )

    #
    # Set up. Tests give their own command: a proc that takes the words
    # after gem, and the folder to run in, and gives [ worked, output ].
    #
    def initialize( out, gems, command = nil )
      @out = out
      @gems = gems
      @command = command || GemCommand.method( :run )
    end

    #
    # Build and install each library, in the order they need each other.
    # One that fails doesn't stop the others, except those that need it.
    # Gives back a Result for each.
    #
    def build( items )
      failed = []
      by_name = items.to_h { |item| [ item.name, item ] }
      return self.class.sorted( by_name.keys ).map { |name| by_name[ name ] }.map do |item|
        why = blocked( item, failed ) || build_one( item )
        failed << item.name if why
        Result.new( item, why.nil?, why )
      end
    end

    #
    # Install the tools for the unit tests that aren't there. Gives back
    # why it couldn't, or nil.
    #
    def install_tools
      missing = TOOLS.reject { |name| @gems.installed( name ) }
      return nil if missing.empty?

      @out.show "Installing #{missing.join( ', ' )}, for the unit tests..."
      worked, log = @command.call( [ 'install', '--no-document', *missing ], Dir.pwd )
      return nil if worked

      @out.warn log
      return "Could not install #{missing.join( ', ' )}."
    end

    #
    # The gem names in the order they need each other.
    #
    def self.sorted( names )
      return names.sort_by { |name| [ FIRST.index( name ) || FIRST.size, name ] }
    end

    #
    # The files in a library's lib folder that its gemspec leaves out,
    # and so its gem would.
    #
    def self.left_out( item )
      dir = File.dirname( item.file )
      files = Dir.glob( 'lib/**/*', base: dir ).select { |f| File.file?( File.join( dir, f ) ) }
      return files - item.spec.files - NOT_PACKED
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # Why the library can't be built, if it needs one that failed. It
    # would otherwise be built against an old or published copy.
    #
    def blocked( item, failed )
      needed = item.spec.runtime_dependencies.map( &:name ) & failed
      return needed.empty? ? nil : "needs #{needed.join( ' and ' )}"
    end

    #
    # Build one library in a scratch copy, and install it. The gem
    # command's output is shown only if it fails. Gives back what failed,
    # or nil.
    #
    def build_one( item )
      @out.show "Building #{item.name} #{item.spec.version}..."
      Dir.mktmpdir( 'goo-build' ) do |scratch|
        copy_source( File.dirname( item.file ), scratch )
        file = "#{item.name}.built.gem"
        steps = { 'build' => [ 'build', File.basename( item.file ), '--output', file ],
                  'install' => [ 'install', '--no-document', "./#{file}" ] }
        steps.each do |name, words|
          worked, log = @command.call( words, scratch )
          next if worked

          @out.warn log
          return "could not #{name} it"
        end
      end
      return nil
    end

    #
    # Copy a source folder, without its git repo or gems built there.
    #
    def copy_source( from, to )
      names = Dir.children( from ).reject { |name| name == '.git' || name.end_with?( '.gem' ) }
      FileUtils.cp_r( names.map { |name| File.join( from, name ) }, to )
    end

  end
end
