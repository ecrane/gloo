# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The newest versions on RubyGems (or the gem server this machine is
# set to use). Asked for all at once, and never for long: with no
# network, goo carries on without them.
#

require 'timeout'

module Goo
  class Published

    # How long to wait for the answers, in seconds.
    WAIT = 8

    # Every gem server that has gloo has this one, so if it's missing
    # the server isn't answering the question.
    SURE_GEM = 'gloo'.freeze

    #
    # Set up. Tests give their own fetch: a proc that takes a gem's name
    # and gives the server's text for it, or nil if it has no such gem.
    #
    def initialize( fetch = nil )
      @fetch = fetch || method( :fetch_info )
    end

    #
    # What's published of one gem for this Ruby: the newest version that
    # runs here, or with none, version is nil and ruby is what the newest
    # one needs.
    #
    Offer = Struct.new( :version, :ruby )

    #
    # The newest version of each gem: { name => version }, with nil for
    # one that isn't published. Nil if the server can't be asked.
    #
    def newest( names )
      return ask( names )&.transform_values { |versions| versions.keys.max }
    end

    #
    # An Offer for each gem: { name => offer }, with nil for one that
    # isn't published. Nil if the server can't be asked.
    #
    def offers( names )
      return ask( names )&.transform_values do |versions|
        next nil if versions.empty?

        here = versions.select { |_, ruby| ruby.satisfied_by?( Gem.ruby_version ) }.keys.max
        Offer.new( here, versions[ versions.keys.max ].to_s )
      end
    end


    # ---------------------------------------------------------------------
    #    Private
    # ---------------------------------------------------------------------

    private

    #
    # Ask for the versions of each gem: { name => { version => the Ruby it
    # needs } }. Nil if the server can't be asked.
    #
    def ask( names )
      names = [ SURE_GEM, *names ].uniq
      texts = Timeout.timeout( WAIT ) { fetch_all( names ) }
      return nil if texts.first.nil?

      return names.zip( texts.map { |text| versions_in( text ) } ).to_h
    rescue StandardError, LoadError
      return nil
    end

    #
    # Ask about every gem at the same time; the answers, in order.
    #
    def fetch_all( names )
      threads = names.map do |name|
        Thread.new { @fetch.call( name ) }.tap { |t| t.report_on_exception = false }
      end
      return threads.map( &:value )
    ensure
      threads&.each( &:kill )
    end

    #
    # The versions in the server's text, each with the Ruby it needs. A
    # line for each version starts with its number (and platform, after a
    # '-') and ends with what it needs: "|checksum:...,ruby:>= 3.2&< 5".
    #
    def versions_in( text )
      return text.to_s.lines.each_with_object( {} ) do |line, versions|
        number = line[ /\A\d[^\s-]*/ ]
        next unless number && Gem::Version.correct?( number )

        version = Gem::Version.new( number )
        ruby = line[ /[|,]ruby:([^,\n]+)/, 1 ]
        versions[ version ] = Gem::Requirement.new( ( ruby || '>= 0' ).split( '&' ) ) unless version.prerelease?
      end
    end

    #
    # Get the server's list of a gem's versions, with RubyGems' own
    # fetcher, which knows about proxies. Nothing is saved.
    #
    def fetch_info( name )
      require 'rubygems/remote_fetcher'
      base = Gem.sources.first.uri.to_s.chomp( '/' )
      return Gem::RemoteFetcher.fetcher.fetch_path( "#{base}/info/#{name}" ).to_s
    rescue Gem::RemoteFetcher::FetchError => e
      return nil if e.message.include?( '404' )

      raise
    end

  end
end
