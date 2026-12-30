require 'test_helper'
require 'round_trip_check'

#
# Every .gloo file in the gloo test suite and the unit test fixtures
# loads and saves back byte-for-byte when nothing has changed. One test
# per file, so a failure names the file.
#
class RoundTripTest < BaseTest

  ROOT = File.expand_path( '../..', __dir__ )
  CORPUS = Dir.glob( File.join( ROOT, 'test.gloo', '**', '*.gloo' ) ) +
           Dir.glob( File.join( ROOT, 'test', 'gloo', 'projects', '**', '*.gloo' ) )

  CORPUS.sort.each do |path|
    rel = path.delete_prefix( "#{ROOT}/" )
    define_method( "test_round_trip #{rel}" ) do
      saved = round_trip_check.check( path )
      assert_nil saved, "#{rel} changed on save, " +
                        ( saved && RoundTripCheck.first_difference( File.binread( path ), saved ) ).to_s
    end
  end

  # The files checked can be real apps: none of their scripts may run.
  def test_the_check_runs_no_scripts
    Dir.mktmpdir do |dir|
      ran = File.join( dir, 'ran.txt' )
      other = File.join( dir, 'other.gloo' )
      file = File.join( dir, 'app.gloo' )
      File.write( other, "other [can] :\n" )
      lines = "    tell app.f to write 'ran'\n    load #{other}\n    show no.such.object\n"
      events = %w[on_load on_error on_exception on_save on_reload on_unload on_quit]
      scripts = events.map { |event| "  #{event} [script] :\n#{lines}" }.join
      File.write( file, "app [can] :\n  f [file] : #{ran}\n#{scripts}second [can] :\n  on_load [script] :\n#{lines}" \
                        "bad [no_such_type] : 1\n" )
      assert_nil round_trip_check.check( file )
      refute File.exist?( ran ), 'a script ran'

      # They would have, without the check: so this tests something.
      engine = Gloo::App::Engine.new( default_context )
      engine.log.quiet = true
      engine.start
      engine.persist_man.load( file )
      assert File.exist?( ran )
    end
  end

  #
  # A check whose engines are quiet, started test engines.
  #
  def round_trip_check
    return RoundTripCheck.new do
      engine = Gloo::App::Engine.new( default_context )
      engine.log.quiet = true
      engine.start
      engine
    end
  end

end
