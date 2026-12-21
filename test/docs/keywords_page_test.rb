require 'test_helper'

#
# docs/keywords.md lists every core verb and object type by hand, with
# its shortcut. These tests compare the page with what's registered, so
# adding, removing or renaming a verb or object type (or changing a
# shortcut) fails here until the page is updated too.
#
# Only gloo's own keywords are compared (classes under Gloo::): the
# Dictionary is shared by every test in the run, and other tests load
# core libraries and register throwaway fixture verbs.
#
class KeywordsPageTest < BaseEngineTest

  PAGE = File.expand_path( '../../docs/keywords.md', __dir__ )

  # A table cell meaning "no shortcut other than the name".
  SAME_AS_NAME = '—'.freeze

  def test_the_verbs_table_matches_the_registered_verbs
    registered = @engine.dictionary.get_verbs
      .select { |v| v.name.start_with?( 'Gloo::' ) }
      .to_h { |v| [ v.keyword, v.keyword_shortcut ] }

    assert_equal registered.sort.to_h, table_under( '## Verbs' ).sort.to_h
  end

  def test_the_object_types_table_matches_the_registered_types
    registered = @engine.dictionary.get_obj_types
      .select { |o| o.name.to_s.start_with?( 'Gloo::' ) }
      .to_h { |o| [ o.typename, o.short_typename ] }

    assert_equal registered.sort.to_h, table_under( '## Object Types' ).sort.to_h
  end

  def test_the_page_is_in_the_readme_reading_list
    readme = File.read( File.expand_path( '../../README.md', __dir__ ) )
    assert_includes readme, '(docs/keywords.md)'
  end

  private

  #
  # Read the table in the section under the given heading into a hash
  # of name => shortcut. A shortcut cell of — means the shortcut is the
  # name itself.
  #
  def table_under( heading )
    section = File.read( PAGE ).split( /^## /, -1 )
      .find { |s| s.start_with?( heading.delete_prefix( '## ' ) + "\n" ) }
    refute_nil section, "no '#{heading}' section in docs/keywords.md"

    rows = section.lines.select { |l| l.start_with?( '| `' ) }
    return rows.to_h do |row|
      name, short = row.split( ' | ' ).first( 2 ).map { |c| code_text( c.delete_prefix( '| ' ) ) }
      [ name, short == SAME_AS_NAME ? name : short ]
    end
  end

  #
  # The text inside a markdown code span: `x`, or `` x `` for text that
  # holds a backtick.
  #
  def code_text( cell )
    cell = cell.strip
    return cell[ 3..-4 ] if cell.start_with?( '`` ' ) && cell.end_with?( ' ``' )
    return cell[ 1..-2 ] if cell.start_with?( '`' ) && cell.end_with?( '`' )

    return cell
  end

end
