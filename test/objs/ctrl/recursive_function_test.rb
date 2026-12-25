require 'test_helper'
require 'tmpdir'

class RecursiveFunctionTest < BaseEngineTest

  SOURCE = <<~GLOO.freeze
    rec [can] :
      calls [int] : 0
      seen [string] :
      found [array] :
      fact [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] : 3
        on_invoke [script] :
          tell rec.calls to inc
          if ^.params.n < 2 then put 1 into ^.result
          if ^.params.n > 1 then put ^.params.n * ~>( ^^.fact ( ^.params.n - 1 ) ) into ^.result
        after_invoke [script] : put 0 into ^.result
        result [int] :
      fib [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] :
        on_invoke [script] :
          put ^.params.n into ^.result
          if ^.params.n > 1 then run ^.split
        split [script] :
          put ~>( ^ ( ^.params.n - 1 ) ) + ~>( ^ ( ^.params.n - 2 ) ) into ^.result
        result [int] :
      even [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] :
        on_invoke [script] :
          put true into ^.result
          if ^.params.n > 0 then put ~>( ^^.odd ( ^.params.n - 1 ) ) into ^.result
        result [bool] :
      odd [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] :
        on_invoke [script] :
          put false into ^.result
          if ^.params.n > 0 then put ~>( ^^.even ( ^.params.n - 1 ) ) into ^.result
        result [bool] :
      walk [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] :
        on_invoke [script] :
          tell ^.result to add ^.params.n
          tell rec.found to add ^.params.n
          if ^.params.n > 1 then invoke ^^.walk ( ^.params.n - 1 )
        result [array] :
      deep [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] :
        on_invoke [script] :
          put ^.params.n into ^.result
          put ^.params.n into rec.calls
          invoke ^^.deep ( ^.params.n + 1 )
        result [int] :
      breaks [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] :
        on_invoke [script] :
          put ^.params.n into ^.result
          if ^.params.n > 0 then invoke ^^.breaks ( ^.params.n - 1 )
          if ^.params.n = 0 then put no.such.thing into ^.result
        result [int] :
      runaway [ƒ] :
        recursive [bool] : true
        on_invoke [script] : run rec.again
        result [int] :
      again [script] : run rec.again
      plain [ƒ] :
        on_invoke [script] :
          put 'before' into ^.result
          run rec.call_plain
          put 'after' into rec.seen
        result [string] :
      call_plain [script] : invoke rec.plain
      twice [ƒ] :
        params [can] :
          n [int] :
        on_invoke [script] : put ^.params.n * 2 into ^.result
        result [int] :
  GLOO

  #
  # Load the functions.
  #
  def setup
    super
    @dir = Dir.mktmpdir
    @file = File.join( @dir, 'rec.gloo' )
    File.write( @file, SOURCE )
    @engine.persist_man.load @file
  end

  #
  # Remove the scratch folder.
  #
  def teardown
    super
    FileUtils.remove_entry( @dir )
  end

  #
  # Run a line of gloo, with no errors, and return it.
  #
  def run_ok( line )
    errors = capture_errors { @engine.parser.run line }
    assert_equal [], errors, line
    return @engine.heap.it.value
  end

  #
  # The object at a path.
  #
  def find( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve
  end

  #
  # No function has frames left, and nothing is still running.
  #
  def assert_nothing_left
    left = find( 'rec' ).children.select { |f| f.is_function? && f.contains_child?( 'frames' ) }
    assert_equal [], left.map( &:pn )
    env = @engine.exec_env
    assert_equal [ 0, 0, 0, 0 ], env.depths
  end

  # ---------------------------------------------------------------------
  #    Results
  # ---------------------------------------------------------------------

  def test_every_way_of_calling
    assert_equal 120, run_ok( 'invoke rec.fact 5' )
    assert_equal 120, run_ok( '~> rec.fact 5' )
    assert_equal 121, run_ok( 'show ~>( rec.fact 5 ) + 1' )
    assert_equal 126, run_ok( 'show invoke( rec.fact 5 ) + ~>( rec.fact 3 )' )
    run_ok 'put 4 into rec.fact.params.n'
    assert_equal 24, run_ok( 'tell rec.fact to invoke' )
    assert_nothing_left
  end

  def test_two_calls_on_a_line_through_the_frame_itself
    assert_equal 55, run_ok( 'invoke rec.fib 10' )
    assert_nothing_left
  end

  def test_functions_that_call_each_other
    assert_equal true, run_ok( 'invoke rec.even 10' )
    assert_equal false, run_ok( 'invoke rec.even 7' )
    assert_nothing_left
  end

  # ---------------------------------------------------------------------
  #    Params and result kept in the function
  # ---------------------------------------------------------------------

  def test_the_outermost_params_and_result_are_kept
    run_ok 'invoke rec.fact 5'
    assert_equal 5, find( 'rec.fact.params.n' ).value
    assert_equal 0, find( 'rec.fact.result' ).value  # after_invoke cleared it
    assert_equal 5, find( 'rec.calls' ).value

    run_ok 'invoke rec.fib 6'
    assert_equal 8, find( 'rec.fib.result' ).value
  end

  def test_a_param_left_out_has_the_functions_value
    assert_equal 6, run_ok( 'invoke rec.fact' )
  end

  def test_an_array_result_is_kept
    2.times { run_ok 'invoke rec.walk 3' }
    result = find( 'rec.walk.result' )
    # The second call started from the first's result, as it would in a
    # function that isn't recursive.
    assert_equal [ 3, 3 ], result.children.map( &:value )
    assert_equal %w[0 1], result.children.map( &:name )
    assert( result.children.all? { |c| c.parent.equal?( result ) } )
    assert_equal [ 3, 2, 1, 3, 2, 1 ], find( 'rec.found' ).children.map( &:value )
  end

  # ---------------------------------------------------------------------
  #    Frames
  # ---------------------------------------------------------------------

  def test_frames_are_there_while_running
    seen = []
    fact = find( 'rec.fact' )
    find( 'rec.calls' ).define_singleton_method( :msg_inc ) do
      seen << fact.find_child( 'frames' ).children.map( &:name )
    end
    run_ok 'invoke rec.fact 3'
    assert_equal [ %w[1], %w[1 2], %w[1 2 3] ], seen
    assert_nothing_left
  end

  def test_saving_while_running_leaves_frames_out
    engine = @engine
    find( 'rec.calls' ).define_singleton_method( :msg_inc ) { engine.persist_man.save 'rec' }
    run_ok 'invoke rec.fact 3'
    assert_equal SOURCE, File.read( @file )
  end

  def test_a_taken_name_is_reported
    @engine.parser.run "create rec.fact.frames as string : 'mine'"
    errors = capture_errors { @engine.parser.run 'invoke rec.fact 3' }
    assert_equal 1, errors.size
    assert_equal false, @engine.heap.it.value
  end

  # ---------------------------------------------------------------------
  #    Errors
  # ---------------------------------------------------------------------

  def test_too_deep
    errors = capture_errors { @engine.parser.run 'invoke rec.deep 1' }
    assert_equal 1, errors.size
    assert_includes errors.first, 'Could not invoke rec.deep: recursion is deeper than 100 calls.'
    assert_equal 100, find( 'rec.calls' ).value
    assert_equal 1, find( 'rec.deep.result' ).value
    assert_nothing_left
  end

  def test_an_error_part_way
    errors = capture_errors { @engine.parser.run 'invoke rec.breaks 3' }
    assert_equal 1, errors.size
    assert_match( /rec\.breaks\.frames\.4\.on_invoke, line 3/, errors.first )
    assert_equal 3, find( 'rec.breaks.result' ).value
    assert_nothing_left
  end

  def test_runaway_recursion_in_a_frame_leaves_nothing
    errors = capture_errors { @engine.parser.run 'invoke rec.runaway' }
    assert_equal 1, errors.size
    assert_includes errors.first, 'runaway recursion'
    assert_nothing_left
  end

  def test_an_interrupt_in_a_frame_leaves_nothing
    find( 'rec.calls' ).define_singleton_method( :msg_inc ) { raise Interrupt }
    assert_raises( Interrupt ) { @engine.parser.run 'invoke rec.fact 3' }
    assert_nil find( 'rec.fact' ).find_child( 'frames' )
  end

  # ---------------------------------------------------------------------
  #    A function that isn't recursive
  # ---------------------------------------------------------------------

  def test_a_function_that_is_not_recursive_cannot_be_reentered
    errors = capture_errors { @engine.parser.run 'invoke rec.plain' }
    assert_equal 1, errors.size
    assert_includes errors.first,
                    'rec.call_plain, line 1: Could not invoke rec.plain: it is already running and is not recursive.'
    assert_equal 'after', find( 'rec.seen' ).value
    assert_equal 'before', find( 'rec.plain.result' ).value
  end

  def test_it_can_be_invoked_again_once_finished
    assert_equal 14, run_ok( 'show ~>( rec.twice 3 ) + ~>( rec.twice 4 )' )
    assert_equal 16, run_ok( 'invoke rec.twice ~>( rec.twice 4 )' )
    capture_errors { @engine.parser.run 'invoke rec.plain' }
    run_ok 'put 1 into rec.twice.params.n'
    assert_equal 2, run_ok( 'tell rec.twice to invoke' )
  end

  def test_recursive_set_to_false
    run_ok 'put false into rec.fact.recursive'
    errors = capture_errors { @engine.parser.run 'invoke rec.fact 3' }
    assert_equal 1, errors.size
    assert_includes errors.first, 'is not recursive'
  end

end
