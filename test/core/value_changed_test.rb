require 'test_helper'
require 'tmpdir'

#
# Objects announce value changes to the running app (so a desktop
# control showing the object updates at once), unless the change is
# made quietly.
#
class ValueChangedTest < BaseEngineTest

  def setup
    super
    @heard = []
    # What each announcement said at the time: path and value.
    @said = []
    @app = make_app( @heard, @said )
  end

  # ---------------------------------------------------------------------
  #    Who hears
  # ---------------------------------------------------------------------

  def test_a_listening_app_hears_a_put
    @engine.parser.run 'create n as int : 1'
    @engine.start_running_app( @app )
    @engine.parser.run 'put 5 into n'
    assert_equal [ 'n' ], @heard.map( &:name )
  end

  def test_the_interpreter_hears_nothing_and_nothing_breaks
    @engine.parser.run 'create n as int : 1'
    @engine.parser.run 'put 5 into n'
    assert_empty @heard
    assert_equal 5, find( 'n' ).value
  end

  def test_an_app_that_does_not_listen_hears_nothing
    other = @engine.factory.create_can( 'other', @engine.heap.root )
    other.define_singleton_method( :start ) {}
    other.define_singleton_method( :stop ) {}
    @engine.start_running_app( other )
    @engine.parser.run 'create n as int : 1'
    @engine.parser.run 'put 5 into n'
    assert_empty @heard
  end

  def test_nothing_is_heard_after_the_app_stops
    @engine.parser.run 'create n as int : 1'
    @engine.start_running_app( @app )
    @engine.stop_running_app
    @heard.clear
    @engine.parser.run 'put 5 into n'
    assert_empty @heard
  end

  # ---------------------------------------------------------------------
  #    What's heard
  # ---------------------------------------------------------------------

  def test_a_message_that_changes_the_value
    @engine.parser.run 'create n as int : 1'
    @engine.start_running_app( @app )
    @engine.parser.run 'tell n to inc'
    assert_equal [ 'n' ], @heard.map( &:name )
  end

  def test_a_function_param
    @engine.parser.run 'create f as ƒ'
    f = find( 'f' )
    @engine.factory.create_int 'x', 0, f.find_child( 'params' )
    @engine.start_running_app( @app )
    @engine.parser.run 'invoke f 7'
    assert_includes @heard.map( &:name ), 'x'
  end

  def test_objects_made_by_loading_a_file
    Dir.mktmpdir do |dir|
      path = File.join( dir, 'v.gloo' )
      File.write( path, "v [can] :\n  n [int] : 3\n" )
      @engine.start_running_app( @app )
      @engine.persist_man.load( path )
    end
    assert_includes @heard.map( &:name ), 'n'
  end

  def test_it_is_not_announced
    @engine.start_running_app( @app )
    @engine.parser.run 'eval 3 + 4'
    assert_empty @heard
  end

  def test_every_object_type_announces_set_value
    @engine.start_running_app( @app )
    quiet = []
    @dic.get_obj_types.each do |klass|
      # An array has no value of its own (setting one is an error).
      next if klass <= Gloo::Objs::Array

      @heard.clear
      begin
        o = klass.new( @engine )
        o.name = klass.typename
        o.set_value( sample_for( klass ) )
      rescue StandardError
        # A type that can't be made bare (the gloo system object), or
        # can't take the sample value, can't be checked here.
        next
      end
      count = @heard.count { |h| h.equal?( o ) }
      quiet << "#{klass.typename} (#{count})" unless count == 1
    end
    assert_empty quiet, "set_value didn't announce exactly once for: #{quiet.join( ', ' )}"
  end

  # ---------------------------------------------------------------------
  #    Not too early
  # ---------------------------------------------------------------------

  def test_a_created_object_is_announced_once_under_its_parent
    @engine.parser.run 'create c as can'
    @engine.start_running_app( @app )
    @engine.parser.run 'create c.n as int : 5'
    assert_equal [ [ 'c.n', 5 ] ], @said
  end

  def test_a_date_is_announced_once_with_its_final_text
    assert_dt_said_once( 'date', '2026-12-14' )
  end

  def test_a_time_is_announced_once_with_its_final_text
    assert_dt_said_once( 'time', '10:30' )
  end

  def test_a_datetime_is_announced_once_with_its_final_text
    assert_dt_said_once( 'datetime', '2026-12-14 10:30' )
  end

  # ---------------------------------------------------------------------
  #    Quietly
  # ---------------------------------------------------------------------

  def test_without_sync_is_quiet
    @engine.parser.run 'create n as int : 1'
    @engine.start_running_app( @app )
    @engine.without_sync { find( 'n' ).set_value( '42' ) }
    assert_empty @heard
    # Still through set_value: '42' became an integer.
    assert_equal 42, find( 'n' ).value
  end

  def test_without_sync_nests
    @engine.parser.run 'create n as int : 1'
    @engine.start_running_app( @app )
    @engine.without_sync do
      @engine.without_sync { find( 'n' ).set_value( 2 ) }
      assert @engine.quiet_sync?
      find( 'n' ).set_value( 3 )
    end
    refute @engine.quiet_sync?
    assert_empty @heard
  end

  def test_changes_are_heard_again_after_an_exception_in_without_sync
    @engine.parser.run 'create n as int : 1'
    @engine.start_running_app( @app )
    assert_raises( RuntimeError ) { @engine.without_sync { raise 'boom' } }
    refute @engine.quiet_sync?
    @engine.parser.run 'put 5 into n'
    assert_equal [ 'n' ], @heard.map( &:name )
  end

  def test_without_sync_returns_the_blocks_value
    assert_equal 7, @engine.without_sync { 7 }
  end

  # ---------------------------------------------------------------------
  #    Arrays announce changes to their list
  # ---------------------------------------------------------------------

  def test_an_array_announces_each_list_message_once
    @engine.parser.run 'create c as array'
    %w[b a c].each { |v| @engine.parser.run "tell c to add ('#{v}')" }
    @engine.parser.run 'create s as string : x;y;z;w'
    @engine.start_running_app( @app )
    [ "tell c to add ('d')", "tell c to add_new ('can')", "tell c to insert_at (0 'e')",
      'tell c to remove_at (-1)', 'tell c to sort', 'tell c to reverse',
      "tell c to add ('a')", 'tell c to unique', "tell s to split_list (';' c)",
      'tell c to delete_children', 'create c.x : new' ].each do |cmd|
      @heard.clear
      @engine.parser.run cmd
      assert_equal 1, @heard.count { |h| h.equal?( find( 'c' ) ) }, cmd
    end
  end

  def test_a_container_does_not_announce_its_list
    @engine.parser.run 'create p as can'
    @engine.parser.run 'create p.b : 2'
    @engine.parser.run 'create p.a : 1'
    @engine.start_running_app( @app )
    @engine.parser.run 'tell p to sort'
    @engine.parser.run 'tell p to remove_at (0)'
    assert_empty @heard
  end

  def test_an_items_value_is_announced_on_the_item
    @engine.parser.run 'create c as array'
    @engine.parser.run "tell c to add ('a')"
    @engine.start_running_app( @app )
    @engine.parser.run "put 'b' into c.0"
    assert_equal [ 'c.0' ], @heard.map( &:pn )
  end

  private

  #
  # An app object that listens, noting each object it hears about, and
  # its path and value at that moment.
  #
  def make_app( heard, said )
    o = @engine.factory.create_can( 'app', @engine.heap.root )
    o.define_singleton_method( :start ) {}
    o.define_singleton_method( :stop ) {}
    o.define_singleton_method( :value_changed ) do |changed|
      heard << changed
      said << [ changed.pn, changed.value ]
    end
    return o
  end

  #
  # Setting an object of the date/time type to the given value is
  # announced once, already with its final text (a string in its type's
  # format, not a Ruby date or time on the way there).
  #
  def assert_dt_said_once( type, given )
    @engine.parser.run "create d as #{type}"
    @engine.start_running_app( @app )
    find( 'd' ).set_value( given )
    assert_equal 1, @said.size, "announced: #{@said.inspect}"
    assert_kind_of String, @said.first[ 1 ]
    assert_equal find( 'd' ).value, @said.first[ 1 ]
  end

  #
  # The object at the top level with the given name.
  #
  def find( name )
    return @engine.heap.root.find_child( name )
  end

  #
  # A value the type should take.
  #
  def sample_for( klass )
    case klass.typename
    when 'integer' then 3
    when 'decimal' then 1.5
    when 'boolean' then true
    when 'date' then '2026-12-04'
    when 'time' then '10:30'
    when 'datetime' then '2026-12-04 10:30'
    else 'x'
    end
  end

end
