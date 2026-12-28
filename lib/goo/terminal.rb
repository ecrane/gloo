# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The terminal's locale settings: is text UTF-8, and if not, what to set.
#

require 'etc'

module Goo
  module Terminal

    #
    # Do the settings say UTF-8? LC_ALL wins over LC_CTYPE, and that over
    # LANG.
    #
    def self.utf8?( env )
      set = %w[LC_ALL LC_CTYPE LANG].map { |name| env[ name ].to_s }.find { |value| !value.empty? }
      return set.to_s.match?( /utf-?8/i )
    end

    #
    # The setting that makes it UTF-8: { name => value }. The one to
    # change is the one that wins now.
    #
    def self.utf8( env )
      name = %w[LC_ALL LC_CTYPE].find { |n| !env[ n ].to_s.empty? } || 'LANG'
      return { name => locale_in( locales ) }
    end

    #
    # The UTF-8 locale to use, from those the machine has: C's where there
    # is one, as it's in no particular language. (An older Linux has none.)
    #
    def self.locale_in( names )
      return names.match?( /^C\.utf-?8$/i ) ? 'C.UTF-8' : 'en_US.UTF-8'
    end

    #
    # The names of the machine's locales, a line for each; empty if it
    # can't say.
    #
    def self.locales
      return IO.popen( %w[locale -a], err: File::NULL, &:read ).to_s.scrub
    rescue SystemCallError
      return ''
    end

    #
    # The user's name, or their number if they have no name (as in some
    # containers).
    #
    def self.user( uid = Process.uid )
      return Etc.getpwuid( uid )&.name || uid.to_s
    rescue ArgumentError
      return uid.to_s
    end

  end
end
