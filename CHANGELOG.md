# Changes since 2.0.0-alpha.5

These changes are on the `efx-2` branch and will be part of the next pre-release.

- **Dynamic rules (stage `6m`)**: 29 rules check a notice against already published notices, through the dynamic rules API of TED Monitor. They are in `validation/stage-6m.efx` and go into the dynamic Schematron only. The validator sets the API URL at run time, in the Schematron variable `apiUrl-tedmon`.
- **XSLT 3.0 required**: both `complete-validation.sch` files now declare `queryBinding="xslt3"`. Use an XSLT 3.0 processor, such as Saxon 12.
- **`WITH EVERY` in EFX rules**: applies a rule set to every element of a node or field, regardless of the predicates declared on it.
- **Semantic assertions in EFX rules**: after `ASSERT` or `OTHERWISE ASSERT`, a rule can state what is required of its field or node, in the place of an expression: `IS NOT EMPTY` (mandatory), `IS NOT PRESENT` (forbidden), `NOT REPEATED`, `NOT MODIFIED VIA …`, `NOT ADDED VIA …`, `NOT REMOVED VIA …`, `OCCURS >= 2`, `LENGTH <= 100`, `VALUE BETWEEN 0 AND 9999`, `IN [...codelist]` and `LIKE 'pattern'`. A client application, such as a form in a browser, can read from a semantic assertion how to configure the control of the field, so that the user cannot enter a wrong value. The validation checks a semantic assertion as it checks any other rule. In `validation/rules.efx`, 2,895 rules are now written as semantic assertions: the mandatory and forbidden fields, the fields that cannot repeat, the code lists, the patterns, the maximum lengths and the number ranges. The Schematron generated from them checks the same things; in some files the asserts of a field are in another order.
- **Decimal numbers**: a decimal number can have any number of digits before the decimal point, as in `12.5` and `9999.99`. Before, a number with more than one digit before the point was a syntax error.
- **Stage `1m` written in EFX**: `validation/stage-1m.efx` replaces the hand-written Schematron, which is now generated. Validation results do not change.
- **New validation rules**: 67 rules added in stages `4` and `5` from the eForms Metadata Database.
- **Simpler EFX-2 expressions**: casts are no longer needed, and one value can be used where a list is expected, as in `count($x)`. Nodes can be counted, as in `count(ND-SubNode)`.
- **Indexes say what they mean**: `$list[at 1]` is the first element of the list, and a bracket that holds a condition only filters.
- **A smaller grammar**: one rule reads every expression, and the EFX translator checks the types.
- **No more context shortcuts**: `.`, `..` and `/` can no longer be written as the context of a template line, a `WITH` clause or a context variable. Write the node or field instead, for example `ND-Root` instead of `/`.
- **Context overrides only after a context variable**: `$c::BT-1` reads a field from the element that `$c` holds, as before. A field or node can no longer stand before `::`, as in `ND-1::BT-1`.
- **No more aliases**: a field or node is written with its identifier, as in `BT-21-Lot`. The SDK metadata defines no aliases.
- **`--- MAIN ---` heading**: a template file may write `--- MAIN ---` before its main template lines. It is required after `--- TEMPLATE ---` sections, and optional for now in a file without them, which translates the same with or without it.
- **`--- TEMPLATE ---` sections**: a template file declares each callable template in a section of its own: the heading, a `PARAMETERS` line if the template takes parameters, and one or more template lines. They replace `LET template:`.
- **Every rule ends with `;`**: in a rules file, each rule (`ASSERT` or `REPORT`, with or without `WHEN`, and `OTHERWISE ASSERT` or `OTHERWISE REPORT`) ends with a semicolon, as declarations already do. A `;` may also end an `#include` line and a single expression.
- **No more EFX-1 forms in EFX-2**: a single expression is written `WITH context COMPUTE expression` (or `WITH context SELECT …`), and a template line `WITH context DISPLAY text;`. The fields in `fields/fields.json` now use this form.
- **One way to name a codelist**: a codelist is written `[...codelist]`, as in `BT-00-Code in [...currency]`. The `#codelist` form is removed. `#` is still used for the flags of `SCOPE`, as in `SCOPE #LAWFULNESS`, in `#{...}`, `#value` and `#include`, and at the start of a template line for a line without an outline number, or with a tag.
- **Notice subtype lists**: the list after `IN` is read in a lexer mode of its own, in which each notice subtype is one token. A dash therefore always separates the two ends of a range, in `E1-E6` as in `1-6`, and the grammar shows it. Rules keep their text.
- **Outline numbers of template lines**: a template line starts with a number (`1`, `12` …) to get this number, with `?` to get the next number among the lines at its level, or with `#` to get no number. A line without any of them gets no number. A line without a number may carry a tag after its `#`, as in `#notice-info`, so that a navigation entry can name it. The view templates translate as before.
- **Lines that invoke a template**: a template is displayed in the place of the line that invokes it. So that line has no outline number or tag and no nested lines, and a line either displays content or invokes a template in all its alternatives: `WHEN … INVOKE t() OTHERWISE INVOKE u();` is allowed, `WHEN … INVOKE t() OTHERWISE DISPLAY …;` is not. The view templates translate as before.
- **Caption of a template line**: in a template line that is not a heading, the colon separates a caption from the content that follows it, as in `#{name}: ${BT-21-Lot}`. The EFX translator passes the caption and the content separately to the application, which decides how to present them. The colon is not displayed. A colon at the end of a template is displayed, and that template has no caption. A heading has no caption, and its colons are displayed as written. The view templates of the SDK are already written in this form.
- **Header section**: a view template can have a header section, after `--- HEADER ---`, which displays the header of the notice. A line that starts with the name of a part of the header, such as `#TITLE` or `#PUBLICATION-DATE`, displays that part. These lines are written in a fixed order, each at most once, and normal lines can follow them.

## Changes in how EFX is written

These matter only if you write EFX of your own or build a tool that reads the EFX grammar. The rules and the view templates of the SDK are already updated.

- **Indexes**: write `[at 1]`, not `[1]`.
- **Casts**: remove them: write `BT-00-Repeatable-Text`, not `(text*)BT-00-Repeatable-Text`.
- **Keyword case**: write statement keywords, such as `WITH`, `LET`, `INDEX` and `BY`, in upper case, and expression keywords, such as `every` and `at`, in lower case.
- **Grouping**: some expressions are grouped differently, as in `1 == 1 in [TRUE]`, read as `1 == (1 in [TRUE])`. Add parentheses where you mean another grouping.
- **Templates**: write `${...}` after `DISPLAY`, as in `WITH ND-Root DISPLAY ${1};`, and do not write `no-unit` after a style, as in `${BT-00-StartDate|short no-unit}`.
- **Rules**: end each rule with `;`, after its `IN` list or its `SCOPE` clause, and remove the `;` written after a rule set.
- **Semantic assertions**: fifteen words are new keywords in the expressions of rules and templates, in upper case only: `IS`, `NOT`, `EMPTY`, `PRESENT`, `REPEATED`, `MODIFIED`, `ADDED`, `REMOVED`, `VIA`, `OCCURS`, `LENGTH`, `VALUE`, `BETWEEN`, `AND` and `LIKE`. For tools that read the grammar: `assertClause` and `otherwiseAssertClause` take an `expression` or a `behaviour`, which is the parser rule of a semantic assertion.
- **EFX-1 forms**: write `WITH context COMPUTE expression` instead of `{context} ${expression}`, `WITH context SELECT reference` instead of `{context} &{reference}`, and `WITH context DISPLAY text;` instead of the template line `{context} text`.
- **Codelists**: write `[...codelist]` instead of `#codelist`.
- **Outline numbers**: write `?` at the start of a template line that relied on an automatic number, and remove the `0` of a line without a number. `0` is no longer accepted.
- **Callable templates**: write a `--- TEMPLATE name ---` section instead of `LET template:name(...)`. If it takes parameters, they go on a `PARAMETERS` line, as in `PARAMETERS text:$name;`. The lines it displays follow. After the last section, write `--- MAIN ---` before the main template lines.
- **Colons in templates**: a colon in the text of a template is now the separator of a caption. Write `\:` for a colon that is text, as in `10\:30` or `https\://example.com`. Apart from colons written `\:`, each template of a line that is not a heading can contain one colon only. Each `WHEN` or `OTHERWISE` alternative has its own template. For tools that read the grammar: `template` is replaced by `normalTemplate` and `headingTemplate`; `displayTemplate`, `chooseDisplayTemplate`, `whenDisplayTemplate` and `otherwiseDisplayTemplate` each exist in a `Normal` and a `Heading` form, such as `displayNormalTemplate` and `displayHeadingTemplate`; a colon in a template is a `Colon` token, and `FreeText` contains a colon only as `\:`.
- **Names**: names that start with `__` cannot be declared.
- **Context overrides**: write `::` only after a context variable, as in `for context:$c in ND-1 return $c::BT-1`. For `BT-1::BT-2`, which reads the BT-2 next to a BT-1, write `BT-2[BT-1 is present]`.
- **Aliases**: write the identifier of a field or node where you wrote its alias. A name that is not an identifier is now a syntax error where a field or node is expected.
- **Selectors**: a selector cannot read an attribute through a context override, as in `&{ND-1::BT-2/@a}`.
- **Results**: a context variable of a field, as `$c` in `for context:$c in BT-00-Text`, gives the value of the field, as the field itself does. An `if` gives a list when one of its branches gives a list, as in `if TRUE then [1] else 2`.
- **Tools that read the grammar**: the typed rules are replaced by one `expression` rule, some rules and tokens are renamed, and a parameter value is read without braces: `1`, not `{1}`.
- **Token names**, for tools that read the grammar: each token is named as its word is spelled. Upper-case keywords are named in capitals, such as `WITH`, `ASSERT`, `TRUE` and `OTHERWISE_ASSERT`, and lower-case keywords in mixed case, such as `In` and `Not`, as before. The asset and label types of labels are named `AssetTypeField`, `LabelTypeHint` and so on. `CRLF` becomes `EndOfLine`, `ContextType` becomes `Context`, `ValueKeyword` becomes `Value`, and `NoticeType` becomes `NoticeSubtype`, read in the lexer mode `NOTICE_SUBTYPE_LIST`. Hidden blanks are of type `Whitespace`, and hidden comments of type `Comment`, in every mode, with two exceptions: an empty line or a line of only a comment is of type `EmptyOrCommentLine`, and the end of a line after a keyword or an outline marker, which may hold a comment, is of type `SkippedComment`. The parser reads the same tokens as before, and the text of EFX does not change.

## Download

You can download the latest version of the eForms SDK from GitHub.

[![GitHub release](https://img.shields.io/github/v/release/OP-TED/eForms-SDK?include_prereleases&label=Download%20&style=flat-square)](https://github.com/OP-TED/eForms-SDK/releases)
