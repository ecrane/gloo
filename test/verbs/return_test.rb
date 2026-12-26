require 'test_helper'

class ReturnTest < BaseEngineTest

  # Functions, scripts and loops that return.
  CODE = <<~GLOO.freeze
    r [can] :
      log [string] :
      kids [array] :
        Ann
        Bob
        Cy
      half [ƒ] :
        params [can] :
          n [int] :
        on_invoke [script] :
          if ^.params.n = 0 then return 'none'
          if ^.params.n = 1 then return no.such.thing
          return ^.params.n / 2
          put 'after' into r.log
        after_invoke [script] :
          put r.log + 'cleaned' into r.log
        result [string] :
      plain [ƒ] :
        on_invoke [script] :
          put 3 into ^.result
          return
          put 4 into ^.result
        result [int] :
      no_result [ƒ] :
        on_invoke [script] : return 5
      list_result [ƒ] :
        on_invoke [script] : return 5
        result [array] :
      can_result [ƒ] :
        on_invoke [script] : return 5
        result [can] :
      helped [ƒ] :
        on_invoke [script] :
          run r.answer
          put it + '!' into ^.result
        result [string] :
      fact [ƒ] :
        recursive [bool] : true
        params [can] :
          n [int] :
        on_invoke [script] :
          if ^.params.n < 2 then return 1
          return ^.params.n * ~>( ^^.fact ( ^.params.n - 1 ) )
        result [int] :
      answer [script] :
        return 'yes'
        put 'after' into r.log
      nothing [script] :
        eval 9
        return
        eval 10
      blank [script] :
        return ''
      caller [script] :
        run r.answer
        put 'caller went on' into r.log
      rep [repeat] :
        times [int] : 5
        index [int] :
        do [script] :
          put r.log + r.rep.index into r.log
          if r.rep.index = 2 then return 'two'
      skip [repeat] :
        times [int] : 3
        index [int] :
        do [script] :
          if r.skip.index = 1 then return
          put r.log + r.skip.index into r.log
      find [each] :
        child [alias] :
        in [alias] : r.kids
        do [script] :
          if ^.child = 'Bob' then return ^.child
      grouped [each] :
        child [alias] :
        in [can] :
          a [can] :
            kind [string] : x
        group_by [string] : kind
        do [script] : return 'found'
        on_group_end [script] : put 'end' into r.log
      wait_for [until] :
        max [int] : 5
        index [int] :
        do [script] : put r.log + 'x' into r.log
        done [script] :
          if r.wait_for.index = 2 then return true
          return false
      until_do [until] :
        do [script] : return 'got it'
        done [script] : eval false
  GLOO

  def setup
    super
    Dir.mktmpdir do |dir|
      path = File.join( dir, 'r.gloo' )
      File.write( path, CODE )
      run_cmd "load #{path}"
    end
  end

  #
  # Run a gloo command.
  #
  def run_cmd( cmd )
    @engine.parser.run cmd
  end

  #
  # What's in it.
  #
  def it_value
    return @engine.heap.it.value
  end

  #
  # An object's value, by its path under r.
  #
  def value( path )
    return Gloo::Core::Pn.new( @engine, "r.#{path}" ).resolve.value
  end

  def test_the_keyword
    assert_equal 'return', Gloo::Verbs::Return.keyword
    assert_equal 'return', Gloo::Verbs::Return.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Return.doc_data
    assert_equal Gloo::Verbs::Return.keyword, data[:name]
    assert_equal Gloo::Verbs::Return.keyword_shortcut, data[:shortcut]
  end

  # ---------------------------------------------------------------------
  #    In a function
  # ---------------------------------------------------------------------

  def test_the_value_goes_into_result_and_the_function_ends
    run_cmd 'invoke r.half 8'
    assert_equal '4', value( 'half.result' ).to_s
    assert_equal '4', it_value.to_s
    assert_equal 'cleaned', value( 'log' )
  end

  def test_an_early_return
    run_cmd 'invoke r.half 0'
    assert_equal 'none', it_value
  end

  def test_with_no_value_it_is_a_break
    run_cmd 'invoke r.plain'
    assert_equal 3, it_value
  end

  def test_a_value_that_cannot_be_worked_out_ends_it_with_false
    run_cmd 'invoke r.half 1'
    assert_equal false, it_value
    assert_equal 'cleaned', value( 'log' )
  end

  def test_no_result_is_an_error
    errors = @engine.run_error_count
    run_cmd 'invoke r.no_result'
    assert_equal errors + 1, @engine.run_error_count
    assert_equal false, it_value
  end

  def test_a_result_that_holds_items_is_an_error
    %w[list_result can_result].each do |name|
      errors = @engine.run_error_count
      run_cmd "invoke r.#{name}"
      assert_equal errors + 1, @engine.run_error_count, name
      assert_equal false, it_value
    end
  end

  def test_in_a_script_the_function_runs_it_ends_only_that_script
    run_cmd 'invoke r.helped'
    assert_equal 'yes!', it_value
  end

  def test_in_a_recursive_function
    run_cmd 'invoke r.fact 5'
    assert_equal 120, it_value
  end

  # ---------------------------------------------------------------------
  #    In a script
  # ---------------------------------------------------------------------

  def test_the_value_goes_into_it_and_the_script_ends
    run_cmd 'run r.answer'
    assert_equal 'yes', it_value
    assert_equal '', value( 'log' ).to_s
  end

  def test_the_script_that_ran_it_carries_on
    run_cmd 'run r.caller'
    assert_equal 'caller went on', value( 'log' )
  end

  def test_the_script_knows_it_returned
    script = Gloo::Core::Pn.new( @engine, 'r.answer' ).resolve
    refute script.returned?
    run_cmd 'run r.answer'
    assert script.returned?
    run_cmd 'run r.nothing'
    refute Gloo::Core::Pn.new( @engine, 'r.nothing' ).resolve.returned?
    assert_equal 9, it_value
    run_cmd 'run r.blank'
    assert Gloo::Core::Pn.new( @engine, 'r.blank' ).resolve.returned?
    assert_equal '', it_value
  end

  def test_typed_at_the_prompt
    run_cmd 'return 5'
    assert_equal 5, it_value
    run_cmd 'return'
    refute @engine.error?
  end

  # ---------------------------------------------------------------------
  #    In a loop
  # ---------------------------------------------------------------------

  def test_a_value_ends_the_loop
    run_cmd 'tell r.rep to run'
    assert_equal '012', value( 'log' )
    assert_equal 'two', it_value
  end

  def test_no_value_skips_to_the_next_pass
    run_cmd 'tell r.skip to run'
    assert_equal '02', value( 'log' )
  end

  def test_finding_an_item_in_an_each
    run_cmd 'tell r.find to run'
    assert_equal 'Bob', it_value
  end

  def test_on_group_end_leaves_the_answer
    run_cmd 'tell r.grouped to run'
    assert_equal 'end', value( 'log' )
    assert_equal 'found', it_value
  end

  def test_in_an_until
    run_cmd 'tell r.wait_for to run'
    assert_equal 'xxx', value( 'log' )
    run_cmd 'tell r.until_do to run'
    assert_equal 'got it', it_value
  end

end
