require 'test_helper'

#
# The gem's file list (gloo.gemspec): the same whether it comes from
# git or, in a copy with no git repo, from the files on disc.
#
class GemspecTest < BaseTest

  ROOT = File.expand_path( '..', __dir__ )
  GEMSPEC = File.join( ROOT, 'gloo.gemspec' )

  # Loaded at the top level, so its GlooGemFiles helper is too.
  SPEC = eval( File.read( GEMSPEC ), TOPLEVEL_BINDING, GEMSPEC )

  def setup
    @spec = SPEC
  end

  def test_files_include_the_library_docs_and_commands
    assert_includes @spec.files, 'lib/gloo.rb'
    assert_includes @spec.files, 'lib/VERSION'
    assert_includes @spec.files, 'docs/application.md'
    assert_includes @spec.files, 'exe/gloo'
  end

  def test_files_leave_out_the_tests
    assert( @spec.files.none? { |f| f.start_with?( 'test/' ) } )
  end

  # With git here, the files on disc must be the ones git would track:
  # committed, and new but not ignored. Folders whose names start with
  # a dot are left out of both, and so are the tests, as in the gem (a
  # committed file can match .gitignore, as test/gloo/debug/verb does).
  def test_files_on_disc_match_what_git_tracks
    skip 'not a git repo' unless File.exist?( File.join( ROOT, '.git' ) )

    git = Dir.chdir( ROOT ) do
      `git ls-files -z --cached --others --exclude-standard`.split( "\x0" )
    end
    git = gem_files( git.reject { |f| in_dot_folder?( f ) || deleted?( f ) } )
    disc = gem_files( Dir.chdir( ROOT ) { GlooGemFiles.on_disc } )
    assert_equal git, disc
  end

  def test_a_name_matches_any_part_of_the_path
    assert GlooGemFiles.ignored?( 'gloo-7.6.gem', '*.gem' )
    assert GlooGemFiles.ignored?( 'lib/x.log', '*.log' )
    assert GlooGemFiles.ignored?( 'docs/.DS_Store', '.DS_Store' )
    refute GlooGemFiles.ignored?( 'lib/gloo.rb', '*.gem' )
  end

  def test_a_path_from_the_top_matches_only_there
    assert GlooGemFiles.ignored?( 'tmp/a.txt', '/tmp/' )
    assert GlooGemFiles.ignored?( 'spec/reports/a.xml', '/spec/reports/' )
    refute GlooGemFiles.ignored?( 'lib/tmp/a.rb', '/tmp/' )
  end

  def test_a_path_with_a_wildcard
    assert GlooGemFiles.ignored?( 'test/gloo/debug/x.txt', 'test/gloo/debug/*' )
    refute GlooGemFiles.ignored?( 'test/gloo/x.txt', 'test/gloo/debug/*' )
  end

  private

  #
  # The files as the gem takes them: sorted, without the tests.
  #
  def gem_files( files )
    return files.reject { |f| f.match( %r{^(test|spec|features)/} ) }.sort
  end

  #
  # Is the file inside a folder whose name starts with a dot?
  #
  def in_dot_folder?( file )
    return file.split( '/' )[ 0...-1 ].any? { |d| d.start_with?( '.' ) }
  end

  #
  # Is the file known to git but deleted from disc?
  #
  def deleted?( file )
    return !File.file?( File.join( ROOT, file ) )
  end

end
