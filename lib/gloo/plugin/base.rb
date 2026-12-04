# 
# A Base class for extensions.
# Used by extensions to register verbs and objects.
# 
module Gloo
  module Plugin
    class Base

      #
      # Is the library a presenter: a way for an app to present itself
      # (web, cli, desktop)? An app can use only one, so a presenter
      # can't be loaded while another is. A presenter library's Init
      # class says so:
      #
      #   def self.presenter?
      #     return true
      #   end
      #
      def self.presenter?
        return false
      end

      # 
      # Register verbs and objects.
      # 
      def register( callback )
        raise NotImplementedError, "Extensions must implement register method"
      end

    end
  end
end
  