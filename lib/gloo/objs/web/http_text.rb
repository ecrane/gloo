# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The text of an HTTP reply. Ruby gives a reply's body as plain bytes,
# which can't be joined with text that has accents or symbols in it.
#

module Gloo
  module Objs
    module HttpText

      #
      # The reply's body as UTF-8 text, converted if the reply says it's
      # in another encoding. Left as it is if it isn't text (an image, for
      # example), or there's none.
      #
      def self.of( response )
        body = response.body
        return body if body.nil?

        charset = encoding_named( response.type_params[ 'charset' ] )
        if charset && charset != Encoding::UTF_8
          return body.dup.force_encoding( charset ).encode( Encoding::UTF_8, invalid: :replace, undef: :replace )
        end

        text = body.dup.force_encoding( Encoding::UTF_8 )
        return text.valid_encoding? ? text : body
      end

      #
      # The encoding with the name in a reply's headers, or nil if there's
      # no such encoding, or no name.
      #
      def self.encoding_named( name )
        return name && Encoding.find( name.delete( '"\'' ).strip )
      rescue ArgumentError
        return nil
      end

    end
  end
end
