require 'test_helper'
require 'tmpdir'

#
# The line an error in a script names: the line as written in the
# script's body, counting comments, blank lines and continued lines.
#
class ScriptLineNumbersTest < BaseEngineTest

  #
  # Load gloo source, as if from a file.
  #
  def load_gloo( source )
    Dir.mktmpdir do |dir|
      path = File.join( dir, 'app.gloo' )
      File.write( path, source )
      @engine.parser.run "load #{path}"
    end
  end

  #
  # Load an app, run its script, and list the lines the errors name.
  #
  def error_lines( source, script = 'p.go' )
    load_gloo source
    return run_error_lines( script )
  end

  #
  # Run a script, and list the lines the errors name.
  #
  def run_error_lines( script = 'p.go' )
    errors = capture_errors { @engine.parser.run "run #{script}" }
    return errors.map { |e| e[ /\A#{script}, line (\d+): /, 1 ].to_i }
  end

  def test_no_comments
    assert_equal [ 1, 2 ], error_lines( "p [can] :\n  go [script] :\n    show x.one\n    show x.two\n" )
  end

  def test_comments_count
    assert_equal [ 3, 5 ], error_lines( <<~GLOO )
      p [can] :
        go [script] :
          eval 1
          # a comment
          show x.three
          # another
          show x.five
    GLOO
  end

  def test_blank_lines_count_before_the_first_command_too
    assert_equal [ 2, 4 ], error_lines( "p [can] :\n  go [script] :\n\n    show x.two\n\n    show x.four\n" )
  end

  def test_a_continued_line_has_its_first_lines_number
    assert_equal [ 1, 4 ], error_lines( <<~'GLOO' )
      p [can] :
        go [script] :
          show x.one and \
            'more' and \
            'more'
          show x.four
    GLOO
  end

  def test_a_command_on_the_declaration_is_line_1
    assert_equal [ 1 ], error_lines( "p [can] :\n  go [script] : show x.one\n" )
  end

  def test_reloading_keeps_the_numbers_right
    source = "p [can] :\n  go [script] :\n    # c\n    show x.two\n"
    load_gloo source
    @engine.parser.run 'unload'
    assert_equal [ 2 ], error_lines( source )
  end

  def test_a_value_made_by_a_script_is_line_1
    load_gloo "p [can] :\n  go [script] :\n    # c\n    show x.two\n"
    @engine.parser.run "put 'show x.one' into p.go"
    assert_equal [ 1 ], run_error_lines
  end

  def test_lines_added_in_code_are_numbered_in_order
    script = @engine.factory.create_script( 'go', '', @engine.heap.root )
    script.add_line 'show x.one'
    script.add_line 'show x.two'
    assert_equal [ 1, 2 ], run_error_lines( 'go' )
  end

  def test_an_array_set_in_code_is_numbered_in_order
    load_gloo "p [can] :\n  go [script] :\n    # c\n    show x.two\n"
    @engine.heap.root.find_child( 'p' ).find_child( 'go' ).set_array_value( [ 'show x.one' ] )
    assert_equal [ 1 ], run_error_lines
  end

  def test_the_recursion_error_names_the_line
    errors = nil
    load_gloo "p [can] :\n  go [script] :\n    # c\n    run p.go\n"
    errors = capture_errors { @engine.parser.run 'run p.go' }
    assert_match( /\Ap\.go, line 2: Could not run p\.go/, errors.first )
  end

end
