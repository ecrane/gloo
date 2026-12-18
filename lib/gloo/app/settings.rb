# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2019 Eric Crane.  All rights reserved.
#
# Application and user settings.
#

require 'yaml'
require 'fileutils'

module Gloo
  module App
    class Settings

      DEFAULT_THEME = 'dark'.freeze
      THEMES = %w[dark light].freeze
      DEFAULT_HISTORY_SIZE = 500
      HISTORY_FILE = 'gloo.history'.freeze

      attr_reader :user_root, :log_path,
        :config_path, :project_path, :ext_path,
        :start_with, :list_indent, :list_levels, :list_docs, :tmp_path,
        :debug_path, :debug, :theme,
        :save_history, :history_size, :history_file

      #
      # Load setting from the yml file.
      # The mode parameter is used to determine if we are running in TEST.
      #
      def initialize( engine, root=nil )
        @engine = engine
        # @mode = mode
        init_root( root )

        init_path_settings
        init_user_settings
      end

      #
      # Show the current application settings.
      # Can be seen in app with 'help settings'
      #
      def show
        theme = @engine.theme
        puts theme.heading( "\n Application Settings:" )
        puts theme.accent( '   Startup with:  ' ) + theme.emphasis( @start_with.to_s )
        puts theme.accent( '   Indent in Listing:  ' ) + theme.emphasis( @list_indent.to_s )
        puts theme.accent( '   List Levels:  ' ) + theme.emphasis( @list_levels.to_s )
        puts theme.accent( '   List Docs:  ' ) + theme.emphasis( @list_docs.to_s )
        puts theme.accent( '   Debug?  ' ) + theme.emphasis( @debug.to_s )
        puts theme.accent( '   Theme:  ' ) + theme.emphasis( @theme )
        puts theme.accent( '   Save History?  ' ) + theme.emphasis( @save_history.to_s )
        puts theme.accent( '   History Size:  ' ) + theme.emphasis( @history_size.to_s )
        puts theme.accent( '   Screen Lines:  ' ) + theme.emphasis( Gloo::App::Settings.lines( @engine ).to_s )
        puts theme.accent( '   Page Size:  ' ) + theme.emphasis( Gloo::App::Settings.page_size( @engine ).to_s )
        self.show_paths
      end

      #
      # Show path settings
      #
      def show_paths
        theme = @engine.theme
        puts theme.heading( "\n Application Paths:" )
        puts theme.accent( '   User Root Path is here:  ' ) + theme.emphasis( @user_root )
        puts theme.accent( '   Projects Path:  ' ) + theme.emphasis( @project_path )
        puts theme.accent( '   Extensions Path:  ' ) + theme.emphasis( @ext_path )
        puts theme.accent( '   Tmp Path:  ' ) + theme.emphasis( @tmp_path )
        puts theme.accent( '   Debug Path:  ' ) + theme.emphasis( @debug_path )
        puts theme.accent( '   History File:  ' ) + theme.emphasis( @history_file )
        puts "\n"
      end

      #
      # Get the number of vertical lines on screen.
      #
      def self.lines engine
        engine.platform.lines
      end

      #
      # Get the number of horizontal columns on screen.
      #
      def self.cols engine
        engine.platform.cols
      end

      #
      # Get the default page size.
      # This is the number of lines of text we can show.
      #
      def self.page_size engine
        Settings.lines( engine ) - 3
      end

      #
      # How many lines should we use for a preview?
      #
      def self.preview_lines
        return 7
      end

      # ---------------------------------------------------------------------
      #    Functions
      # ---------------------------------------------------------------------

      # 
      # Running in app mode, so overriding the root project path.
      # 
      def override_project_path path
        @engine.log.debug "Root project path is #{path}"

        @project_path = path
      end

      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # Initialize gloo's root path.
      #
      def init_root root
        if root
          @user_root = root
        else
          @user_root = File.join( Dir.home, 'gloo' )
        end
      end

      #
      # Get the app's required directories.
      #
      def init_path_settings
        Dir.mkdir( @user_root ) unless File.exist?( @user_root )

        @log_path = File.join( @user_root, 'logs' )
        Dir.mkdir( @log_path ) unless File.exist?( @log_path )

        @config_path = File.join( @user_root, 'config' )
        Dir.mkdir( @config_path ) unless File.exist?( @config_path )
        @history_file = File.join( @config_path, HISTORY_FILE )

        @ext_path = File.join( @user_root, 'extensions' )
        Dir.mkdir( @ext_path ) unless File.exist?( @ext_path )

        @debug_path = File.join( @user_root, 'debug' )
        Dir.mkdir( @debug_path ) unless File.exist?( @debug_path )
      end

      #
      # Initialize the user settings for the currently
      # running environment.
      #
      def init_user_settings
        settings = get_settings

        @project_path = settings[ 'gloo' ][ 'project_path' ]
        if @project_path.blank?
          @project_path = File.join( @user_root, 'projects' )
        end

        init_tmp_path( settings[ 'gloo' ][ 'tmp_path' ] )

        @start_with = settings[ 'gloo' ][ 'start_with' ]
        @list_indent = settings[ 'gloo' ][ 'list_indent' ]
        @list_levels = settings[ 'gloo' ][ 'list_levels' ]
        @list_docs = settings[ 'gloo' ][ 'list_docs' ] == true

        @debug = settings[ 'gloo' ][ 'debug' ]

        @theme = settings[ 'gloo' ][ 'theme' ]&.strip&.downcase
        @theme = DEFAULT_THEME unless THEMES.include?( @theme )

        @save_history = settings[ 'gloo' ][ 'save_history' ] == true
        init_history_size( settings[ 'gloo' ][ 'history_size' ] )
      end

      #
      # Set how many commands are kept in the saved history: the
      # history_size setting if it's a whole number above zero, or
      # the default.
      #
      def init_history_size( size )
        valid = size.is_a?( Integer ) && size.positive?
        @history_size = valid ? size : DEFAULT_HISTORY_SIZE
      end

      #
      # Set the tmp folder: the tmp_path setting if there is one (a
      # leading ~ is expanded), or tmp under the user root. Created
      # if it isn't there yet.
      #
      def init_tmp_path( path )
        @tmp_path = path.blank? ? File.join( @user_root, 'tmp' ) : File.expand_path( path.to_s )
        FileUtils.mkdir_p( @tmp_path ) unless File.exist?( @tmp_path )
      end

      #
      # Get the app's required directories.
      #
      def get_settings
        f = File.join( @config_path, 'gloo.yml' )
        create_settings( f ) unless File.exist?( f )
        return YAML.load_file f
      end

      #
      # Create settings file.
      #
      def create_settings( file )
        IO.write( file, get_default_settings )
      end

      #
      # Get the value for default settings.
      #
      def get_default_settings
        projects = File.join( @user_root, 'projects' )
        tmp = File.join( @user_root, 'tmp' )
        str = <<~TEXT
          #
          # Gloo configuration
          #
          gloo:

            #
            # Root directory for projects.
            # Update this with the directory with your gloo projects.
            #
            project_path: #{projects}

            #
            # Folder for temporary files, such as scratch files written by
            # tests. Scripts get it with $.gloo_tmp.
            #
            tmp_path: #{tmp}

            #
            # Run this script when starting up gloo.
            # (Only if a script file is not specified.)
            # A bare filename (no path) is looked up in the config directory
            # above. Either way, the .gloo extension is assumed if left off.
            #
            start_with:

            #
            # Indentation (spaces) when showing an object outline.
            #
            list_indent: 2

            #
            # Show listing the object tree,
            # how many levels of children will be shown?
            # Children at deeper levels will be hidden.
            #
            list_levels: 3

            #
            # When listing the object tree, also show each object's doc (the
            # comment declared immediately above it in its source file), if it
            # has one.
            #
            list_docs: false

            #
            # Show debug statements in the log?
            #
            debug: false

            #
            # Color theme for console output: dark or light.
            # Match this to your terminal's background.
            #
            theme: #{DEFAULT_THEME}

            #
            # Save the commands typed at the gloo prompt, and bring them
            # back the next time gloo starts. They're kept as plain text
            # in #{HISTORY_FILE}, in the config directory, without
            # duplicates. A command that starts with a space isn't saved.
            #
            save_history: false

            #
            # How many commands to keep in the saved history.
            #
            history_size: #{DEFAULT_HISTORY_SIZE}
        TEXT
        return str
      end

    end
  end
end
