# Operators

Gloo operators can be used to do basic math and to compare values.

**Contents**

- Math Operators
- Grouping
- Joining Values
- Comparison Operators
- Logical Operators
- Example

## Math Operators

These are the gloo math operators:

```
+   addition
-   subtraction
*   multiplication
/   division
```

How to write numbers (`5`, `-5`, `2.50`, `.5`, `1.0e3`) is in Language, Objects, Literals.

Integers and decimal numbers mix as numbers. An integer with an integer gives an integer; a decimal on either side gives a decimal, so `1 + 2.5` is `3.5` and `3 * 1.5` is `4.5`.

Dividing an integer by an integer gives an integer, rounded down: `7 / 2` is `3`, and `-7 / 2` is `-4`. For the fraction, make either side a decimal: `7.0 / 2` is `3.5`. Dividing by zero is an error.

Integers can be as large as needed: `123456789012345678901234567890 * 10` is exact. Decimals are binary floating point, so a result can be a tiny bit off (`0.1 + 0.2` shows `0.30000000000000004`); use `round` or `format` on a decimal to show it to a fixed number of places. Very large and very small decimals show in exponent form (`2.0e+20`, `1.0e-07`), a whole-number decimal keeps its `.0` (`1.5 * 2` is `3.0`), and a negative zero shows as `-0.0`.

`-`, `*` and `/` use text as a number: `10 - '4'` is `6` and `'7.0' / 2` is `3.5`. Text that isn't a number is used as 0, with a warning (`'a' is not a number; using 0.`); blank text is 0 without one. `+` is different: with text it joins (see Joining Values).

An expression is worked out strictly left to right. Math has no precedence, so `2 + 3 * 4` is `20` (`2 + 3` first, then `* 4`), not `14`. To work out one part first, put it in parentheses (see Grouping). The one exception is `and`, `or` and `not` (see Logical Operators).

## Grouping

A group in parentheses is worked out first, and its value is used in its place: `2 + ( 3 * 4 )` is `14`, and `( 1 + 2 ) * 3` is `9`. Groups nest to any depth, `2 * ( 3 * ( 1 + 1 ) )` is `12`, and the parentheses can touch what's inside them: `((1 + 2) * (3 + 4))` is `21`. Outside a group, everything is still worked out left to right.

```
> show 2 * ( 3 + 4 )
> put ( price + tax ) * qty into total
> if ( a = b ) then show 'same'
> tell d to round ( 1 + 1 )
```

A group works anywhere gloo expects a value: `eval`, `show`, `put`, the condition and commands of `if` and `unless`, and a message's parameters: a group is one parameter, so `tell s to sub ( 'a' + 'b' ) 'x'` replaces `ab` with `x`. Where a verb expects an object path instead, parentheses build the path (see Language, Syntax, Computed Object Paths): `put 2 * ( 3 + 4 ) into ( 'list.' n )` uses both.

Parentheses only ever group. A group at the end of a line is part of the value like anywhere else: `show 'total: ' ( 2 + 3 )` shows `total: 5`. The extra parts some verbs take are written with words instead: `show`'s color follows `in` (`show 'done' in green`), `log`'s level follows `as` (`log 'started' as info`), a message's parameters follow its name (`tell list to sort 'author'`), and a hard redirect ends with `hard`.

Parentheses inside quotes are text: `show 'a (b)'` shows `a (b)`. A parenthesis without its partner, or an empty `( )`, is a syntax error.

## Joining Values

`+` also joins strings: `"hello" + " world"` is `hello world`. When two values sit side by side with no operator between them, gloo joins them with `+` too.

`+` joins whenever there's text on either side, so a number and text join as text: if `count` is 3, `show count ' items'` shows `3 items`, and `5 + '5'` is `55`. To add text that holds a number, put it into an integer or decimal first.

`and` is another way to write `+`. It reads better when building a string out of several pieces:

```
> put first_name and ' ' and last_name into full_name
> put VPM_ROOT and 'Tasks/' and file_name into path
```

Used this way, `and` is exactly `+`, so it joins text and adds numbers: `'a' and 'b'` is `ab`, and `3 and 4` is `7`. After `true` or `false`, it asks a question instead: are both true? (See Logical Operators.) Because it's an operator, `and` is never looked up as an object, even if one by that name exists.

Joining and math both work left to right, so a label in front of a sum is joined before the sum is worked out. `show 'total: ' 2 + 3 * 4` joins `'total: '` and `2` first, then `3` (giving `total: 23`), then tries to multiply that text by `4`: it warns `'total: 23' is not a number; using 0.` and shows `0`. Group the math:

```
> show 'total: ' ( 2 + 3 * 4 )
total: 20
```

The `+` can be left out, since values side by side are joined.

## Comparison Operators

Strings, integers, decimal numbers and booleans can be compared. An integer and a decimal are compared as numbers, so `1 = 1.9` is false and `1 < 1.5` is true.

A number and text that holds a number are compared as numbers: `'5' < 10` and `3 = '3'` are both true. A number and other text are compared as text, so `3 = 'abc'` is false.

`<`, `>`, `<=` and `>=` put strings in dictionary order. Case is ignored first, and only when two strings have the same letters does a capital come first: `'apple' < 'Banana'` and `'Banana' < 'banana'` are both true. `=` and `!=` still tell capitals apart (`'x' = 'X'` is false), so for any two strings exactly one of `<`, `=` and `>` is true.

When either side is a boolean, `=` and `!=` read the other side as true or false, by the same rule as a condition, whichever side it's on: `true = 'true'`, `1 = true` and `false = ''` are all true. Text that is neither, such as `'abc'`, equals neither `true` nor `false`. See Language, Syntax, What Counts as True. True and false have no order, so `<`, `>`, `<=` and `>=` with a boolean are false, with a warning.

These are the gloo comparison operators:

```
=   equal (== also works, as an alternate spelling — not a separate identity check)
!=  not equal
>   greater than
<   less than
>=  greater than or equal to
<=  less than or equal to
```

## Logical Operators

To ask several things at once, join the questions with these words:

```
and   are both true?
or    is either one true?
not   turns around what follows it
```

```
> if a > 1 and b > 1 then show 'both'
> if name = '' or name = 'none' then show 'no name'
> if not loaded then run load
> put count > 0 and not done into can_add
```

The answer is always `true` or `false`. Each side counts as true or false by the same rule as a condition (see Language, Syntax, What Counts as True), so text such as `'abc'` is false, with a warning. `or` doesn't give a default: `name or 'none'` is `true` or `false`, never the name.

**No parentheses needed.** The right side of `and` or `or` is everything up to the next `and` or `or`, and `not` turns around everything up to there too. So `a > 1 and b > 1` asks what it seems to, and `not a = b` is `not ( a = b )`. This is the one exception to working strictly left to right.

**`and` and `or` are equal**, and work left to right: `a or b and c` is `( a or b ) and c`. (In many languages `and` goes first.) To group them another way, use parentheses: `a or ( b and c )`.

**They stop once the answer is known.** If the left side of `and` is false, or of `or` is true, the right side isn't worked out. So `n != 0 and 10 / n > 2` never divides by zero, and a mistake on the right side isn't reported until that side is needed.

**`and` has two jobs.** After `true` or `false` (a comparison, a `[bool]`, or `it` after a question) it's the logical one. After anything else, it joins (see Joining Values). To join text onto true or false, use `+` or no operator: `show done ' <- done?'`.

As parameters of a function or message, put them in a group, like any operator: `~>( f ( a or b ) )`. These words are never looked up as objects, even if one by that name exists.

An `if` runs one command. To do several when a condition is true, put them in a script and run it: `if ok then run on_both`.

## Example

Here are some examples of math operator usage:

```
> show 2 + 5
> put 12 / 3 into x
> show 23 * 3 - 6
```

And some examples of comparison operator usage:

```
> show 2 = 2
> show 2 != 2
> show 2 > 2
> show 2 < 2
> show 2 >= 2
> show 2 <= 2

> if a = b then show "the strings are equal"
> if x > y then run my_script
> put x != y into my_bool
```

See also: Put, Show.
