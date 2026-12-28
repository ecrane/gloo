# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# goo test: run the tests, from source.
#

module Goo
  module Commands
    class Test < Goo::Command

      VERB = 'test'.freeze
      SUMMARY = 'Run the tests, from source.'.freeze
      USAGE = [ 'goo test', 'goo test web', 'goo test test/verbs/show_test.rb', 'goo test libs', 'goo test exts', 'goo test all' ].freeze
      DETAILS = <<~TEXT.freeze
        With no name, it tests the project you're in: gloo, a library or an
        extension. The Ruby unit tests run first, then the gloo tests. A file
        or folder runs only the tests in it. libs is every library, exts every
        extension, and all is gloo and both, with a summary at the end.

        gloo and the libraries are all used from source. A library has to be
        installed once even so, as load lib looks for its gem.

        If a folder has the same name as a project, put a / after it: test is
        the library gloo-test, and test/ the folder.
      TEXT
      OPTIONS = {
        '--unit' => 'Only the unit tests.',
        '--gloo' => 'Only the gloo tests.',
        '--gem' => 'Only the gloo tests, with the installed gloo and libraries.'
      }.freeze
      EQUIVALENT = [ 'rake test', 'ruby lib/run.rb --test --quiet test.gloo/' ].freeze
      NEEDS = %i[gloo_source].freeze

      # The words for a whole group, and the kinds of project in it.
      GROUPS = {
        'libs' => %i[library],
        'exts' => %i[extension],
        'all' => Project::KINDS
      }.freeze

      # How a kind of test went, in the summary.
      OK = 'ok'.freeze
      FAILED = 'FAILED'.freeze
      NOT_RUN = 'not run'.freeze
      NONE = '-'.freeze

      #
      # What to test: a project, and the files of each kind.
      #
      Job = Struct.new( :project, :unit, :gloo )

      #
      # Set up with what runs the tests, and the projects there are.
      #
      def initialize( context )
        super
        @tester = context.tester
        @projects = Projects.new( @source, @gems )
      end

      #
      # Test what was named, or the project you're in. The exit status is
      # 1 if anything failed.
      #
      def run( words, options )
        @options = options
        raise Error, '--unit and --gem do not go together: the unit tests always use the source.' if only?( '--unit' ) && only?( '--gem' )

        group = GROUPS[ words.first ] if words.size == 1
        jobs = group ? group_jobs( words.first, group ) : jobs_for( words )
        jobs.each { |job| stop_if_missing( job ) } unless group
        results = jobs.map { |job| run_job( job ) }
        show_results( results ) if results.size > 1
        return results.flatten.include?( FAILED ) ? 1 : 0
      end


      # ---------------------------------------------------------------------
      #    Private
      # ---------------------------------------------------------------------

      private

      #
      # Was the option given?
      #
      def only?( option )
        return @options.include?( option )
      end

      #
      # The job for the project: its files, or those in the path, of the
      # kinds asked for.
      #
      def job( project, path = nil )
        unit = only?( '--gloo' ) || only?( '--gem' ) ? [] : project.unit_files( path )
        gloo = only?( '--unit' ) ? [] : project.gloo_files( path )
        return Job.new( project, unit, gloo )
      end

      #
      # A job for each project of the kinds, except the libraries that need
      # a newer Ruby. If gloo itself can't run, nothing can.
      #
      def group_jobs( word, kinds )
        projects = @projects.all.select { |p| kinds.include?( p.kind ) }
        raise Error, "There are no #{word} to test: goo can't find any (see goo version)." if projects.empty?

        lost = only?( '--gem' ) ? [] : @tester.missing_for_gloo
        raise Error, missing_message( 'gloo', lost ) unless lost.empty?

        too_new, usable = projects.partition { |p| p.spec && !@gems.runs_here?( p.spec ) }
        too_new.each { |p| @out.show "Leaving out #{p.name}: it needs Ruby #{p.spec.required_ruby_version}." }
        return usable.map { |p| job( p ) }
      end

      #
      # The jobs for what was typed: names, files or folders. Nothing means
      # the current folder's project.
      #
      def jobs_for( words )
        return [ checked( current, 'this project' ) ] if words.empty?

        return words.map do |word|
          project = @projects.named( word )
          checked( project ? job( project ) : job_for_path( word ), word )
        end
      end

      #
      # The job, if it has any tests to run.
      #
      def checked( job, name )
        return job unless job.unit.empty? && job.gloo.empty?

        raise Error, "There are no tests to run for #{name}#{" with #{@options.join( ' ' )}" unless @options.empty?}."
      end

      #
      # The job for the project the current folder is in.
      #
      def current
        project = @projects.containing( @source.here )
        return job( project ) if project

        raise Error, "Test what? This folder isn't in gloo, a library or an extension that goo is using " \
                     '(see goo version). Name one, such as web, or use libs, exts or all.'
      end

      #
      # The job for a file or folder.
      #
      def job_for_path( word )
        path = File.expand_path( word, @source.here )
        unless File.exist?( path )
          raise Error, "There's nothing called #{word} to test. Give a project, such as gloo or web, a file or folder, libs, exts or all."
        end

        path = File.realpath( path )
        project = @projects.containing( path )
        return job( project, path ) if project

        raise Error, "#{word} isn't in gloo, a library or an extension that goo is using (see goo version)."
      end

      #
      # Stop before running anything if the tests need a gem that isn't
      # installed.
      #
      def stop_if_missing( job )
        lost = @tester.missing( job.project, unit: job.unit, gloo: job.gloo, installed: only?( '--gem' ) )
        raise Error, missing_message( job.project.name, lost ) unless lost.empty?
      end

      #
      # What's missing, and what to do.
      #
      def missing_message( name, lost )
        return "Could not test #{name}: #{lost.join( ', ' )} #{lost.size == 1 ? "isn't" : "aren't"} installed. " \
               "To see what to do: #{Goo.typed} show env"
      end

      #
      # Run a job's tests, unit then gloo. Gives back the summary's row:
      # the name, how each kind went, and a remark. In a run of
      # a group, tests that need a missing gem aren't run.
      #
      def run_job( job )
        remarks = []
        unit = run_kind( job, :unit, remarks )
        gloo = run_kind( job, :gloo, remarks )
        return [ job.project.name, unit, gloo, remarks.uniq.join( '; ' ) ]
      end

      #
      # Run a job's tests of one kind, and say how it went.
      #
      def run_kind( job, kind, remarks )
        files = job[ kind ]
        return NONE if files.empty?

        lost = @tester.missing( job.project, kind => files, installed: only?( '--gem' ) )
        unless lost.empty?
          remarks << "#{lost.join( ', ' )} not installed"
          return NOT_RUN
        end

        @out.title "\n#{job.project.name}, #{kind} tests"
        passed = kind == :unit ? @tester.run_unit( job.project, files ) : @tester.run_gloo( job.project, files, installed: only?( '--gem' ) )
        return passed ? OK : FAILED
      end

      #
      # Show how each project went.
      #
      def show_results( results )
        @out.show
        @out.table( [ '', 'unit', 'gloo', '' ], results )
        failed = results.count { |row| row.include?( FAILED ) }
        @out.show
        return @out.show( @out.paint( "#{failed} failed.", :error ) ) if failed.positive?

        @out.show results.flatten.include?( NOT_RUN ) ? 'What was run passed. Not everything was run.' : 'All passed.'
      end

    end
  end
end
