require 'test_helper'
require 'tmpdir'

class ContextTest < BaseEngineTest

  def test_showing_the_context
    assert @engine.running
    assert_equal 'root', @engine.heap.context.to_s

    i = @engine.parser.parse_immediate '@'
    i&.run
    assert_equal 'root', @engine.heap.context.to_s
  end

  def test_setting_the_context
    assert @engine.running
    assert_equal 'root', @engine.heap.context.to_s

    i = @engine.parser.parse_immediate '@ bob'
    i&.run
    assert_equal 'bob', @engine.heap.it.to_s
  end

  def test_setting_the_context_back_to_root
    assert @engine.running
    assert_equal 'root', @engine.heap.context.to_s

    @engine.parser.run 'context bob'
    assert_equal 'bob', @engine.heap.it.to_s

    @engine.parser.run 'context root'
    assert_equal 'root', @engine.heap.it.to_s
  end

  def test_setting_the_context_to_a_computed_path
    @engine.parser.run 'create p as string : bob'
    @engine.parser.run 'context ( p )'
    refute @engine.error?
    assert_equal 'bob', @engine.heap.context.to_s
    assert_equal 'bob', @engine.heap.it.to_s
  end

  def test_setting_the_context_to_a_computed_path_with_implicit_concat
    @engine.parser.run 'create p as string : bob'
    @engine.parser.run "context ( p '.sub' )"
    refute @engine.error?
    assert_equal 'bob.sub', @engine.heap.context.to_s
  end

  def test_setting_the_context_from_an_unknown_object_is_an_error
    @engine.parser.run 'context ( no_such_obj )'
    assert @engine.error?
    assert_equal 'root', @engine.heap.context.to_s
  end

  #
  # Load a program with a script at t.go, which each test gives, and
  # places for the context to be.
  #
  def load_program( *lines )
    body = lines.map { |line| "    #{line}" }.join( "\n" )
    @engine.parser.run 'create out as string'
    file = File.join( @dir, 'ctx.gloo' )
    File.write( file, <<~GLOO )
      t [can] :
        v [string] : t
        go [script] :
      #{body}
        moves [script] :
          context t.b
        reads [script] :
          put @.v into out
        fails [script] :
          context t.b
          tell no.such.thing to run
        stops [script] :
          context t.b
          break
        forever [script] :
          context t.b
          run t.forever
        a [can] :
          v [string] : a
          c [can] :
            v [string] : c
        b [can] :
          v [string] : b
    GLOO
    @engine.parser.run "load #{file}"
  end

  #
  # Run the test with a scratch folder.
  #
  def run
    Dir.mktmpdir do |dir|
      @dir = dir
      super
    end
  end

  #
  # The value of the out object.
  #
  def out
    return @engine.heap.root.find_child( 'out' ).value
  end

  def test_a_script_starts_with_its_callers_context
    load_program 'context t.a', 'run t.reads'
    @engine.parser.run 'run t.go'
    assert_equal 'a', out
  end

  def test_a_script_starts_with_the_prompts_context
    load_program 'run t.reads'
    @engine.parser.run 'context t.a'
    @engine.parser.run 'run t.go'
    assert_equal 'a', out
  end

  def test_a_script_does_not_change_its_callers_context
    %w[moves stops fails].each do |name|
      load_program 'context t.a', "run t.#{name}", 'put @.v into out'
      @engine.parser.run 'run t.go'
      assert_equal 'a', out, name
      @engine.parser.run 'tell t to unload'
      @engine.parser.run 'tell out to unload'
    end
  end

  def test_runaway_recursion_does_not_change_the_callers_context
    load_program 'context t.a', 'run t.forever', 'put @.v into out'
    @engine.parser.run 'run t.go'
    assert_equal 'a', out
    assert_equal 'root', @engine.heap.context.to_s
  end

  def test_a_script_does_not_change_the_prompts_context
    load_program 'context t.a'
    @engine.parser.run 'run t.go'
    assert_equal 'root', @engine.heap.context.to_s
  end

  def test_the_path_is_worked_out_when_the_context_is_set
    load_program 'context t.a', 'context @.c', 'run t.reads'
    @engine.parser.run 'run t.go'
    assert_equal 'c', out

    @engine.parser.run 'tell t to unload'
    @engine.parser.run 'tell out to unload'
    load_program 'context ^.a.c', 'put it into out'
    @engine.parser.run 'run t.go'
    assert_equal 't.a.c', out
  end

  def test_from_root_a_context_path_is_a_full_path
    load_program 'context root', 'put @.t.a.v into out'
    @engine.parser.run 'run t.go'
    assert_equal 'a', out
  end

  def test_a_relative_path_with_nothing_to_measure_from_is_an_error
    @engine.parser.run 'context bob'
    @engine.parser.run 'context ^.x'
    assert @engine.error?
    assert_equal 'bob', @engine.heap.context.to_s
    assert_equal false, @engine.heap.it.value
  end

  def test_setting_it_is_confirmed_at_the_prompt_but_not_in_a_script
    shown = shown_by { @engine.parser.run 'context bob' }
    assert_equal [ 'Context: bob' ], shown

    load_program 'context t.a'
    assert_empty( shown_by { @engine.parser.run 'run t.go' } )
  end

  def test_with_no_path_it_is_always_shown
    load_program 'context t.a', 'context'
    assert_equal [ 'Context: t.a' ], shown_by { @engine.parser.run 'run t.go' }
  end

  #
  # The lines shown while the block runs.
  #
  def shown_by
    lines = []
    @engine.log.define_singleton_method( :show ) { |msg, *_rest| lines << msg }
    yield
    return lines
  ensure
    @engine.log.singleton_class.remove_method( :show )
  end

  def test_the_keyword
    assert_equal 'context', Gloo::Verbs::Context.keyword
  end

  def test_the_keyword_shortcut
    assert_equal '@', Gloo::Verbs::Context.keyword_shortcut
  end

  def test_doc_data
    data = Gloo::Verbs::Context.doc_data
    assert_equal Gloo::Verbs::Context.keyword, data[:name]
    assert_equal Gloo::Verbs::Context.keyword_shortcut, data[:shortcut]
  end

end
