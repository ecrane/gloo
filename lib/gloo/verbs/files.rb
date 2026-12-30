# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2022 Eric Crane.  All rights reserved.
#
# Show all the currently loaded files.
#

module Gloo
  module Verbs
    class Files < Gloo::Core::Verb

      KEYWORD = 'files'.freeze
      KEYWORD_SHORT = 'fs'.freeze

      #
      # Run the verb.
      #
      def run
        warn_extra_words
        return @engine.heap.it.set_to( 0 ) unless @engine.persist_man.maps
        
        @engine.persist_man.maps.each do |map|
          @engine.log.show "#{map.obj_path} - #{map.pn}"
        end
        @engine.heap.it.set_to @engine.persist_man.maps.count
      end

      #
      # Get the Verb's keyword.
      #
      def self.keyword
        return KEYWORD
      end

      #
      # Get the Verb's keyword shortcut.
      #
      def self.keyword_shortcut
        return KEYWORD_SHORT
      end

      # ---------------------------------------------------------------------
      #    Private functions
      # ---------------------------------------------------------------------

      private

      # ---------------------------------------------------------------------
      #    Verb Documentation
      # ---------------------------------------------------------------------

      #
      # Get the verb's documentation data.
      #
      def self.doc_data
        {
          :name => KEYWORD,
          :shortcut => KEYWORD_SHORT,
          :description => 'Show a list of all loaded files and their ' \
            'associated objects. Each line is an object and the file ' \
            'it is saved to: the object\'s full path, then the file. A ' \
            'file is listed once, however many times it was loaded.',
          :syntax => [ 'files' ],
          :result => 'The list of files and associated objects is shown ' \
            'in output. It is set to the number of files that have been loaded.',
          :examples => <<~EXAMPLES.strip
            > files
          EXAMPLES
        }
      end

    end
  end
end
