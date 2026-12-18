grammar Efx;

options { tokenVocab=EfxLexer;}

/*
 * The eForms Expression Language (EFX) is a Domain Specific Language (DSL) designed
 * to work with eForms notices. EFX is designed to allow the user to:
 * - define expressions that can be used to perform computations on eForms notice data,
 * - define validation rules for eForms notices,
 * - define templates that can be used to visualise eForms notices.
 *
 * eForms notice data are addressed by dereferencing eForms Fields and Nodes.
 * eForms Fields point to data elements in an eForms notice.
 * eForms Nodes point to structural elements in the eForms notice that contain other Nodes and/or Fields.
 *
 * EFX expressions are the building blocks used in both validation rules and templates.
 * EFX expressions always require an evaluation context relative to which all the Fields and Nodes 
 * referenced by the expression will be dereferenced.
 *
 * EFX templates are composed of a series of template-lines which can be nested using
 * python-style indentation to define a hierarchical structure for notice visualisation.
 * 
 * A template-line together with any nested template-lines form a template-block.
 * An EFX template-file therefore can be thought of as a hierarchy of nested template-blocks.
 * The template-blocks at the leaf level of this hierarchy, are composed of a single template-line.
 *
 * Each template-line is anchored to a context which is used for the evaluation of 
 * the EFX expressions contained in the template-line. The entire template-block will evaluated as many times 
 * as the number of elements matched by the context of the corresponding template-line.
 */

// ================================================================
//  EFX Expressions
// ================================================================

/**************************************
  Using the lexer's DEFAULT_MODE
 **************************************/

/*
 * A single-expression is typically used to evaluate a condition.
 * If you do not need to process EFX templates, then you can create a full EFX parser that parses these expressions.
 * A single-expression contains two parts: a context-declaration and an expression, or a selection.
 *
 * Syntax: WITH context, params COMPUTE expression, or WITH context, params SELECT selection for a selector,
 * optionally followed by a semicolon
 */
singleExpression
    : WITH context=(FieldId | NodeId) (Comma parameterList)? (COMPUTE expression | SELECT selection) Semicolon? EOF
    ;

/****************************************************************************** 
  Expressions are matched when the lexical analyser is in EXPRESSION mode 
 ******************************************************************************/


/* 
 * An expression-block starts with a $ and contains the expression to be evaluated inside curly braces, or it can be a LET expression or a shorthand reference.
 */
expressionBlock
    : standardExpressionBlock
    | shorthandFieldValueReferenceFromContextField
    ;

standardExpressionBlock
    : LET expression Semicolon
    | StartExpressionBlock expression EndBlock // for backward compatibility
    ;

shorthandFieldValueReferenceFromContextField
    : ShorthandFieldValueReferenceFromContextField
    ;

/*
 * The selection of a single expression (WITH ... SELECT). A selector yields the reference itself rather than its value: the translated selector identifies
 * the elements rather than reading them. It exists so that a host application can ask EFX where
 * something is, instead of what it contains.
 * The reference is resolved exactly as it would be in an expression: relative to the declared
 * context, unless written as an absolute reference. A selector may only appear at the top level;
 * it is not an expression and cannot be nested inside one.
 */

selection
    : fieldContext
    | nodeContext
    | attributeReference
    ;

// A selector is not an expression, so the attribute it selects keeps a rule of its own.
attributeReference: fieldContext Slash AtPrefix attributeName=Identifier;

functionInvocation: FunctionPrefix functionName=Identifier OpenParenthesis argumentList? CloseParenthesis;
dynamicFunctionInvocation: functionInvocation;

/**************************************
  Parameters & Arguments
 **************************************/

/*
 * Represents a list of parameters passed to a function or a singleExpression. 
 */
parameterList: parameterDeclaration (Comma parameterDeclaration)*;

/*
 * Represents a list of arguments passed to a function.
 * Each argument can be any expression. The expression will
 * be evaluated and the result will be passed to the function through
 * the corresponding parameter.
 */
argumentList: argument (Comma argument)*;
argument: expression;

parameterDeclaration: typeDeclaration Colon VariablePrefix parameterName=Identifier;

// Parameter values are not part of an EFX expression. 
// However, an EFX Parser can and should be used to parse and validate them.
// The parameterValue rule below defines the valid parameter values. 
// A parameter value is a literal written on its own, so the EFX lexer must start in EXPRESSION mode
// to recognise it.
parameterValue: (scalarParameterValue | sequenceParameterValue) EOF;
scalarParameterValue: stringLiteral | numericLiteral | dateLiteral | timeLiteral | dateTimeLiteral | durationLiteral | booleanLiteral;
sequenceParameterValue: stringSequenceLiteral | numericSequenceLiteral | dateSequenceLiteral | timeSequenceLiteral | dateTimeSequenceLiteral | durationSequenceLiteral | booleanSequenceLiteral;

/*
 * The declared type of a variable, parameter or function: a primitive, and a star for a sequence.
 */
typeDeclaration: primitiveType Star?;
primitiveType: Text | Indicator | Number | Date | Time | DateTime | Duration;

/**************************************
  Expressions
 **************************************/

/*
 * Types and cardinality are not part of the grammar: the translator infers them.
 * Earlier alternatives bind tighter: the predicate x[c], the index x[at n] and the path steps,
 * then * / %, then + -, then the conditions, each binding tighter than the ones listed after it,
 * then the comparisons, then and, then or. So a == b in c compares a with the result of b in c.
 * The prefix forms come last, so the expression after else, satisfies or return extends as far
 * to the right as it can: if c then 1 else 2 == 3 compares 2 with 3.
 * A context override, $c::BT-1, reads a field or a node from the element that a context variable
 * holds. Only a context variable can stand before the two colons.
 * A predicate keeps the elements of a sequence for which its condition holds; an index selects
 * the nth element of the whole sequence. The keyword at tells the two apart, so the parser
 * decides on the token after the bracket. After the name of a dictionary, the same brackets
 * hold the key to look up; the parser cannot tell a dictionary from a sequence, so the key is
 * read as a predicate and the translator decides.
 */
expression
    : OpenParenthesis expression CloseParenthesis                       # parenthesizedExpression
    | expression OpenBracket predicate CloseBracket                     # predicateOrLookupExpression
    | expression OpenBracket At expression CloseBracket                 # indexedExpression
    | expression Slash AtPrefix attributeName=Identifier                # attributeExpression
    | variableReference ColonColon linkedFieldReference                 # fieldFromContextExpression
    | variableReference ColonColon simpleNodeReference                  # nodeFromContextExpression
    | expression Colon RawValue                                         # rawValueExpression
    | expression Colon DateTimeProperty                                 # dateTimeExpression
    | expression Colon PreferredLanguage                                # preferredLanguageExpression
    | expression Colon PreferredLanguageText                            # preferredLanguageTextExpression
    | expression operator=(Star | Slash | Percent) expression           # multiplicativeExpression
    | expression operator=(Plus | Minus) expression                     # additiveExpression
    | expression modifier=Not? In expression                            # membershipCondition
    | expression Is modifier=Not? Unique In expression                  # uniqueValueCondition
    | expression Is modifier=Not? Empty                                 # emptinessCondition
    | expression Has modifier=No? Duplicates                            # duplicatesCondition
    | expression modifier=Not? Like pattern=StringLiteral               # likePatternCondition
    | expression Is modifier=Not? Present                               # presenceCondition
    | expression operator=Comparison expression                         # comparisonExpression
    | expression And expression                                         # logicalAndCondition
    | expression Or expression                                          # logicalOrCondition
    | If expression Then expression Else expression                     # conditionalExpression
    | (Every | Some) iteratorList Satisfies expression                  # quantifiedExpression
    | For iteratorList Return Distinct? expression                      # iterationExpression
    | OpenBracket expression (Comma expression)* CloseBracket           # listExpression
    | literal                                                           # literalExpression
    | reference                                                         # referenceExpression
    | fieldProperty                                                     # fieldPropertyExpression
    | codelistReference                                                 # codelistExpression
    | builtInFunction                                                   # builtInFunctionExpression
    ;

iteratorList: iteratorExpression (Comma iteratorExpression)*;
iteratorExpression
    : primitiveType Colon VariablePrefix variableName=Identifier In expression                    # valueIterator
    | Context Colon VariablePrefix variableName=Identifier In (fieldContext | nodeContext)     # contextIterator
    ;

/**************************************
  Literals
 **************************************/

literal: stringLiteral | numericLiteral | booleanLiteral | dateLiteral | timeLiteral | dateTimeLiteral | durationLiteral;

stringLiteral: StringLiteral | UuidV4Literal;
numericLiteral: Minus? (IntegerLiteral | DecimalLiteral);
booleanLiteral: trueBooleanLiteral | falseBooleanLiteral;
trueBooleanLiteral: ALWAYS | TRUE;
falseBooleanLiteral: NEVER | FALSE;
dateLiteral: DateLiteral;
timeLiteral: TimeLiteral;
dateTimeLiteral: DateTimeLiteral;
durationLiteral: DayTimeDurationLiteral | YearMonthDurationLiteral;

// Sequence literals
stringSequenceLiteral: OpenBracket stringLiteral (Comma stringLiteral)* CloseBracket;
booleanSequenceLiteral: OpenBracket booleanLiteral (Comma booleanLiteral)* CloseBracket;
numericSequenceLiteral: OpenBracket numericLiteral (Comma numericLiteral)* CloseBracket;
dateSequenceLiteral: OpenBracket dateLiteral (Comma dateLiteral)* CloseBracket;
timeSequenceLiteral: OpenBracket timeLiteral (Comma timeLiteral)* CloseBracket;
dateTimeSequenceLiteral: OpenBracket dateTimeLiteral (Comma dateTimeLiteral)* CloseBracket;
durationSequenceLiteral: OpenBracket durationLiteral (Comma durationLiteral)* CloseBracket;

/**************************************
  References
 **************************************/

/*
 * A reference is a reference and nothing more. A bracket after it, an attribute, a value property
 * and a context override after a context variable are alternatives of the expression rule above,
 * so the parser never has to look past a bracket to decide what it is reading.
 */
reference
    : fieldReference
    | nodeReference
    | variableReference
    | functionInvocation
    ;

fieldReference: absoluteFieldReference | linkedFieldReference;
absoluteFieldReference: Slash linkedFieldReference;
linkedFieldReference: simpleFieldReference (Colon linkedFieldProperty)?;
simpleFieldReference: fieldId = FieldId;
fieldMention: fieldId = FieldId (Colon linkedFieldProperty)?;
// A linked field property names another field: the one linked to this field's privacy settings.
linkedFieldProperty: PublicationDate | JustificationCode | JustificationDescription;

nodeReference: absoluteNodeReference | simpleNodeReference;
absoluteNodeReference: Slash simpleNodeReference;
simpleNodeReference: NodeId;

variableReference: VariablePrefix variableName=Identifier;

/*
 * Contexts are not expressions: a context declaration, an iterator over contexts, a dictionary
 * index and a selector take a field or a node, with its predicates and indexes in the order
 * written.
 */
fieldContext: (absoluteFieldReference | linkedFieldReference) contextBracket*;
nodeContext: (absoluteNodeReference | simpleNodeReference) contextBracket*;
contextBracket: OpenBracket (predicate | At position=expression) CloseBracket;
// The condition in brackets, or the key after the name of a dictionary.
predicate: expression;

/*
 * The privacy properties of a field describe the field, not its value.
 * The four that say whether a field was withheld, is withheld, is disclosed or is masked can follow
 * a field with a predicate or an index, as after MASKED (see unlessMaskedTemplate). The predicate
 * or the index selects the occurrences that isMasked and isDisclosed look at:
 * BT-00-Text[BT-00-Code == 'x']:isMasked is true when any of the occurrences selected is masked,
 * and isDisclosed when none of them is. For a field with a withholding condition, all four look
 * only at the occurrences selected that satisfy the condition; for any other field, wasWithheld
 * and isWithheld depend only on what the notice withholds.
 * Whether a field can be withheld, and its privacy code, concern the field itself.
 */
fieldProperty
    : withholdableField Colon WasWithheld                               # fieldWasWithheldProperty
    | withholdableField Colon IsWithheld                                # fieldIsWithheldProperty
    | withholdableField Colon IsDisclosed                               # fieldIsDisclosedProperty
    | withholdableField Colon IsMasked                                  # fieldIsMaskedProperty
    | fieldMention Colon IsWithholdable                                 # fieldIsWithholdableProperty
    | fieldMention Colon PrivacyCode                                    # fieldPrivacyCodeProperty
    ;

codelistReference
    : OpenBracket Ellipsis codelistName=Identifier CloseBracket
    ;

/**************************************
  Built-in functions
 **************************************/

/*
 * One alternative per built-in function, grouped by what it returns. The translator resolves the
 * arguments against the built-in's signatures.
 */
builtInFunction
    : booleanFunction
    | numericFunction
    | stringFunction
    | dateFunction
    | timeFunction
    | dateTimeFunction
    | durationFunction
    | sequenceFunction
    ;

booleanFunction
    : Not                   OpenParenthesis expression CloseParenthesis                                     # notFunction
    | ContainsFunction      OpenParenthesis haystack=expression Comma needle=expression CloseParenthesis     # containsFunction
    | StartsWithFunction    OpenParenthesis haystack=expression Comma needle=expression CloseParenthesis     # startsWithFunction
    | EndsWithFunction      OpenParenthesis haystack=expression Comma needle=expression CloseParenthesis     # endsWithFunction
    | SequenceEqualFunction OpenParenthesis expression Comma expression CloseParenthesis                     # sequenceEqualFunction
    | Indicator             OpenParenthesis expression CloseParenthesis                                     # indicatorConversionFunction
    | Empty                 OpenParenthesis expression CloseParenthesis                                     # emptyFunction
    ;

numericFunction
    : CountFunction             OpenParenthesis expression CloseParenthesis                                 # countFunction
    | CountDuplicatesFunction   OpenParenthesis expression CloseParenthesis                                 # countDuplicatesFunction
    | Number                    OpenParenthesis expression CloseParenthesis                                 # numberConversionFunction
    | SumFunction               OpenParenthesis expression CloseParenthesis                                 # sumFunction
    | MinFunction               OpenParenthesis expression CloseParenthesis                                 # minFunction
    | MaxFunction               OpenParenthesis expression CloseParenthesis                                 # maxFunction
    | AverageFunction           OpenParenthesis expression CloseParenthesis                                 # averageFunction
    | StringLengthFunction      OpenParenthesis expression CloseParenthesis                                 # stringLengthFunction
    | IndexOfFunction           OpenParenthesis expression Comma expression CloseParenthesis                # indexOfFunction
    | IndexOfSubstringFunction  OpenParenthesis expression Comma expression CloseParenthesis                # indexOfSubstringFunction
    | AbsoluteFunction          OpenParenthesis expression CloseParenthesis                                 # absoluteFunction
    | RoundFunction             OpenParenthesis expression CloseParenthesis                                 # roundFunction
    | RoundDownFunction         OpenParenthesis expression CloseParenthesis                                 # roundDownFunction
    | RoundUpFunction           OpenParenthesis expression CloseParenthesis                                 # roundUpFunction
    | YearFunction              OpenParenthesis expression CloseParenthesis                                 # yearFunction
    | MonthFunction             OpenParenthesis expression CloseParenthesis                                 # monthFunction
    | DayFunction               OpenParenthesis expression CloseParenthesis                                 # dayFunction
    | HoursFunction             OpenParenthesis expression CloseParenthesis                                 # hoursFunction
    | MinutesFunction           OpenParenthesis expression CloseParenthesis                                 # minutesFunction
    | SecondsFunction           OpenParenthesis expression CloseParenthesis                                 # secondsFunction
    | YearsFunction             OpenParenthesis expression CloseParenthesis                                 # yearsFunction
    | MonthsFunction            OpenParenthesis expression CloseParenthesis                                 # monthsFunction
    | DaysFunction              OpenParenthesis expression CloseParenthesis                                 # daysFunction
    ;

stringFunction
    : SubstringFunction             OpenParenthesis expression Comma start=expression (Comma length=expression)? CloseParenthesis           # substringFunction
    | SubstringBeforeFunction       OpenParenthesis expression Comma delimiter=expression CloseParenthesis                                   # substringBeforeFunction
    | SubstringAfterFunction        OpenParenthesis expression Comma delimiter=expression CloseParenthesis                                   # substringAfterFunction
    | Text                          OpenParenthesis expression CloseParenthesis                                                              # textConversionFunction
    | ConcatFunction                OpenParenthesis expression (Comma expression)* CloseParenthesis                                          # concatFunction
    | StringJoinFunction            OpenParenthesis expression Comma expression CloseParenthesis                                             # stringJoinFunction
    | FormatNumberFunction          OpenParenthesis expression Comma format=expression CloseParenthesis                                      # formatNumberFunction
    | FormatShortFunction           OpenParenthesis expression (Comma expression)? CloseParenthesis                                          # formatShortFunction
    | FormatMediumFunction          OpenParenthesis expression (Comma expression)? CloseParenthesis                                          # formatMediumFunction
    | FormatLongFunction            OpenParenthesis expression (Comma expression)? CloseParenthesis                                          # formatLongFunction
    | UpperCaseFunction             OpenParenthesis expression CloseParenthesis                                                              # upperCaseFunction
    | LowerCaseFunction             OpenParenthesis expression CloseParenthesis                                                              # lowerCaseFunction
    | NormalizeSpaceFunction        OpenParenthesis expression CloseParenthesis                                                              # normalizeSpaceFunction
    | TrimFunction                  OpenParenthesis expression CloseParenthesis                                                              # trimFunction
    | TrimLeftFunction              OpenParenthesis expression CloseParenthesis                                                              # trimLeftFunction
    | TrimRightFunction             OpenParenthesis expression CloseParenthesis                                                              # trimRightFunction
    | PadLeftFunction               OpenParenthesis expression Comma expression Comma padChar=expression CloseParenthesis                    # padLeftFunction
    | PadRightFunction              OpenParenthesis expression Comma expression Comma padChar=expression CloseParenthesis                    # padRightFunction
    | ReplaceFunction               OpenParenthesis expression Comma search=expression Comma replacement=expression CloseParenthesis         # replaceFunction
    | ReplaceRegexFunction          OpenParenthesis expression Comma pattern=expression Comma replacement=expression CloseParenthesis        # replaceRegexFunction
    | RepeatFunction                OpenParenthesis expression Comma expression CloseParenthesis                                             # repeatFunction
    | UrlEncodeFunction             OpenParenthesis expression CloseParenthesis                                                              # urlEncodeFunction
    | CapitalizeFirstFunction       OpenParenthesis expression CloseParenthesis                                                              # capitalizeFirstFunction
    | PreferredLanguageFunction     OpenParenthesis expression CloseParenthesis                                                              # preferredLanguageFunction
    | PreferredLanguageTextFunction OpenParenthesis expression CloseParenthesis                                                              # preferredLanguageTextFunction
    ;

dateFunction
    : Date                     OpenParenthesis expression CloseParenthesis                                  # dateConversionFunction
    | AddDurationFunction      OpenParenthesis expression Comma expression CloseParenthesis                 # addDurationFunction
    | SubtractDurationFunction OpenParenthesis expression Comma expression CloseParenthesis                 # subtractDurationFunction
    | CurrentDateFunction      OpenParenthesis CloseParenthesis                                             # currentDateFunction
    ;

timeFunction
    : Time                  OpenParenthesis expression CloseParenthesis                                     # timeConversionFunction
    | CurrentTimeFunction   OpenParenthesis CloseParenthesis                                                # currentTimeFunction
    ;

/*
 * A date-time is a moment: a date with its time. No field has this type. A date-time comes from a
 * literal (2026-12-17T10:00:00Z), from date-time(text), from current-date-time(), or from the
 * dateTime property of a date or time field (BT-05(a)-notice:dateTime), which joins the field with
 * the field that the SDK pairs it with.
 * The date-time has the timezone of the time: the timezone of the date is always ignored, also
 * when the two differ. When the date or the time is missing, there is no date-time.
 * A date-time minus a date-time gives a duration, and two date-times can be compared. A date-time
 * plus or minus a duration gives a date-time, with the operators or with add-duration and
 * subtract-duration, which are listed with the date functions.
 */
dateTimeFunction
    : DateTime                OpenParenthesis expression CloseParenthesis                                   # dateTimeConversionFunction
    | CurrentDateTimeFunction OpenParenthesis CloseParenthesis                                              # currentDateTimeFunction
    ;

durationFunction
    : DayTimeDurationFunction   OpenParenthesis expression CloseParenthesis                                 # dayTimeDurationConversionFunction
    | YearMonthDurationFunction OpenParenthesis expression CloseParenthesis                                 # yearMonthDurationConversionFunction
    ;

sequenceFunction
    : DistinctValuesFunction    OpenParenthesis expression CloseParenthesis                                 # distinctValuesFunction
    | GetDuplicatesFunction     OpenParenthesis expression CloseParenthesis                                 # getDuplicatesFunction
    | ValueUnionFunction        OpenParenthesis expression Comma expression CloseParenthesis                # valueUnionFunction
    | ValueIntersectFunction    OpenParenthesis expression Comma expression CloseParenthesis                # valueIntersectFunction
    | ValueExceptFunction       OpenParenthesis expression Comma expression CloseParenthesis                # valueExceptFunction
    | SortFunction              OpenParenthesis expression CloseParenthesis                                 # sortFunction
    | ReverseFunction           OpenParenthesis expression CloseParenthesis                                 # reverseFunction
    | SubsequenceFunction       OpenParenthesis expression Comma start=expression (Comma length=expression)? CloseParenthesis  # subsequenceFunction
    | SplitFunction             OpenParenthesis expression Comma delimiter=expression CloseParenthesis      # splitFunction
    ;

// ================================================================
//  Shared grammar rules
// ================================================================

/*
 * Declares a typed variable with an initial value.
 * Used for global variables in templates and global/stage-level variables in rules.
 */
variableDeclaration: LET variableInitializer Semicolon;

/*
 * A context-declaration block specifies the evaluation context for the associated expressions.
 * It may include variable declarations before and/or after the context declaration.
 * In templates, the context acts as a for-loop: the template-line evaluates as many times as
 * the number of elements matched by the context-declaration. The entire template-block
 * (including nested template-lines) is evaluated on each iteration.
 * In validation rules, the context is set via the WITH clause for all rules in the rule-set.
 * Local variables declared here are available within the enclosing scope.
 */
contextDeclarationBlock
    : (variableList Comma)? contextDeclaration (Comma variableList)?
    ;

contextDeclaration: contextVariableInitializer | fieldContext | nodeContext;

variableList: variableInitializer (Comma variableInitializer)*;

/*
 * Declares a typed local variable with an initial value.
 * In templates, local variables are visible within the template-line and any nested template-lines.
 * In validation rules, local variables declared in a WITH clause are visible to all rules in the rule-set.
 * Note that EFX does not allow the declaration of uninitialised variables.
 * Also note that contextVariableInitializer is not matched by variableInitializer.
 * This is because only one contextVariableInitializer is allowed in a contextDeclarationBlock.
 */
variableInitializer
    : typeDeclaration Colon VariablePrefix variableName=Identifier Assignment expression          # typedVariableInitializer
    | Dynamic Colon VariablePrefix variableName=Identifier Assignment dynamicFunctionInvocation  # dynamicVariableInitializer
    ;

// Context variable initializer - only accept fieldContext or nodeContext
contextVariableInitializer:     Context Colon VariablePrefix variableName=Identifier Assignment (fieldContext | nodeContext);

// ================================================================
//  EFX Validation Rules
// ================================================================

/*
 * An EFX rules-file consists of:
 * - optional global variable declarations (used across all stages)
 * - stage sections (each representing a validation stage like "3b", "4", etc.); a file that is
 *   only included in another may have none, such as a file of declarations
 *
 * Each stage section contains:
 * - optional stage-level variable declarations (LET statements)
 * - one or more rule-sets
 *
 * Rules within a stage can target different notice types via the IN clause.
 * The transpiler groups rules by stage + notice-type to generate output files.
 *
 * The global level supports variable declarations, API endpoint declarations,
 * and API function declarations. Dictionaries are not supported.
 */
rulesFile: includeDirective* apiEndpointDeclaration* (dynamicFunctionDeclaration | globalVariableDeclaration)* (validationStage | includeDirective)* EOF;

includeDirective: IncludeDirective IncludePath;

/*
 * Named API endpoint declaration with optional compile-time default URL.
 * Generated as Schematron <param> elements, overridable at runtime.
 */
apiEndpointDeclaration: ENDPOINT endpointName=StringLiteral (AT endpointUrl=StringLiteral)? Semicolon;

/*
 * API function declaration. Declares an external API-backed boolean function
 * with typed parameters. The function is invoked using the standard function
 * call syntax (?name(args)) and validated via StrictArguments.
 * API functions always return boolean (represented as a tri-state integer at runtime:
 * 1 = true, 0 = false, -1 = error).
 * The optional "boolean :" prefix is an explicit return type annotation for readability.
 */
dynamicFunctionDeclaration: LET Dynamic Colon FunctionPrefix functionName=Identifier OpenParenthesis parameterList? CloseParenthesis CALL API endpointName=StringLiteral? onErrorClause? Semicolon;
onErrorClause: Comma? ON ERROR (WARN | REJECT) errorLabel=StringLiteral?;

/*
 * Global variable declarations that apply across all stages.
 */
globalVariableDeclaration
    : variableDeclaration
    ;

/*
 * A stage section represents a validation stage (e.g., "3b", "4", "1a").
 * Format: ---- STAGE stage-id ----
 * Contains optional stage-level variable declarations and one or more rule-sets.
 */
validationStage
    : StageHeaderStart StageIdentifier StageHeaderEnd stageVariableDeclaration* ruleSet+
    ;

/*
 * Stage-level variable declarations within a stage section.
 */
stageVariableDeclaration
    : variableDeclaration
    ;

/*
 * A rule-set defines one or more validation rules sharing the same context.
 * Structure: WITH [vars,] context [, vars] [WHEN cond] ASSERT|REPORT expr AS severity rule-id FOR field IN notice-types; [OTHERWISE ASSERT|REPORT ...;]
 * Variables in WITH are evaluated at pattern/parent level (before context) or at context level (after context).
 * WHEN provides conditional application of the rule.
 * ASSERT or REPORT defines the validation expression. ASSERT can state a behaviour instead.
 * AS specifies the severity (ERROR/WARNING/INFO) and rule ID.
 * FOR specifies which field or node this rule validates.
 * IN specifies which notice types this rule applies to (use IN * or IN ANY to apply to all).
 * Each rule ends with a semicolon. The rules after the first one of a rule-set may be indented.
 */
ruleSet
    : withClause rules
    | withClause conditionalRules fallbackRule
    ;

/*
 * WITH clause uses the same contextDeclarationBlock as templates.
 * It allows variable declarations before and/or after the context declaration.
 * WITH EVERY makes the rule apply to every element of the context's kind: the predicates on
 * the last step of the declared node or field are left out of the rule context.
 */
withClause
    : WITH EVERY? contextDeclarationBlock
    ;

rules: (simpleRule | conditionalRule)+;
conditionalRules: conditionalRule+;

simpleRule: indentation? (assertClause | reportClause) asClause forClause inClause scopeClause? Semicolon;
conditionalRule: indentation? whenClause (assertClause | reportClause) asClause forClause inClause scopeClause? Semicolon;
fallbackRule: indentation? (otherwiseAssertClause | otherwiseReportClause) asClause forClause inClause scopeClause? Semicolon;

/*
 * WHEN clause provides conditional application of the rule.
 * The rule only applies when the condition evaluates to true.
 */
whenClause
    : WHEN expression
    ;

/*
 * ASSERT clause defines a condition that must be true for the rule to pass (triggers when false).
 * The condition is written either as an expression, or as a behaviour of the field or node that
 * the rule validates (see the behaviour rule below).
 * REPORT clause defines a condition that, when true, triggers a report (triggers when true).
 * A REPORT clause takes an expression only.
 */
assertClause
    : ASSERT (expression | behaviour)
    ;

reportClause
    : REPORT expression
    ;

/*
 * A behaviour states how the field or node that the rule validates (its FOR target) behaves.
 * It is written after ASSERT, or after OTHERWISE ASSERT, in the place of an expression.
 * A client application, such as a form in a browser, can use it to configure its controls, so
 * that the user cannot enter a wrong value. The validation checks it as it checks any other rule.
 * A behaviour names no field or node: it always applies to the FOR target of its rule.
 * An ASSERT or OTHERWISE ASSERT that is written with a behaviour is called a semantic assertion
 * in the documentation of EFX.
 *
 * - IS NOT EMPTY: the target is mandatory.
 * - IS NOT PRESENT: the target is forbidden.
 * - NOT REPEATED: the target appears at most once.
 * - NOT MODIFIED: the value of the target may not be modified.
 * - NOT ADDED: no occurrence of the target may be added.
 * - NOT REMOVED: no occurrence of the target may be removed.
 * - OCCURS: the number of times that the target appears is limited, by a comparison
 *   (OCCURS >= 2) or by a range (OCCURS BETWEEN 2 AND 5).
 * - LENGTH: the number of characters of the value is limited, by a comparison (LENGTH <= 100)
 *   or by a range (LENGTH BETWEEN 2 AND 100).
 * - VALUE: the value, which is a number, is limited, by a comparison (VALUE >= 0) or by a range
 *   (VALUE BETWEEN 0 AND 9999).
 * - IN: the value is one of the codes of a codelist (IN [...indicator]).
 * - LIKE: the value, written as text, matches a pattern (LIKE '^[0-9]+$').
 *
 * Both bounds of BETWEEN are included.
 *
 * NOT MODIFIED, NOT ADDED and NOT REMOVED are followed by VIA and an expression. The expression is
 * the check that the validation runs. It is mandatory, because the check cannot be known from the
 * behaviour: it needs an earlier notice, which a dynamic function reads. A client application uses
 * the behaviour and the condition of WHEN, and does not need the expression.
 */
behaviour
    : IS NOT EMPTY                                                    # mandatoryBehaviour
    | IS NOT PRESENT                                                  # forbiddenBehaviour
    | NOT REPEATED                                                    # notRepeatedBehaviour
    | NOT MODIFIED VIA expression                                     # notModifiedBehaviour
    | NOT ADDED VIA expression                                        # notAddedBehaviour
    | NOT REMOVED VIA expression                                      # notRemovedBehaviour
    | OCCURS Comparison number=IntegerLiteral                         # limitCountBehaviour
    | OCCURS BETWEEN lower=IntegerLiteral AND upper=IntegerLiteral    # limitCountBehaviour
    | LENGTH Comparison number=IntegerLiteral                         # limitSizeBehaviour
    | LENGTH BETWEEN lower=IntegerLiteral AND upper=IntegerLiteral    # limitSizeBehaviour
    | VALUE Comparison number=numericLiteral                          # limitRangeBehaviour
    | VALUE BETWEEN lower=numericLiteral AND upper=numericLiteral     # limitRangeBehaviour
    | IN codelistReference                                            # limitValuesBehaviour
    | LIKE pattern=StringLiteral                                      # matchPatternBehaviour
    ;

/*
 * AS clause specifies the severity and rule ID.
 * Format: AS severity rule-id
 */
asClause
    : AS severity ruleId
    ;

/*
 * Severity can be ERROR, WARNING, or INFO.
 */
severity
    : ERROR
    | WARNING
    | INFO
    ;

/*
 * Rule ID follows the pattern R-XXX-XXX where X is alphanumeric.
 * Used for error message translation lookup.
 */
ruleId
    : RuleIdentifier
    ;

/*
 * FOR clause specifies which field or node this rule validates.
 * Can target a field or a node (associated with a form group).
 * This is used to organize validators by target for efficient lookup.
 */
forClause
    : FOR (simpleFieldReference | simpleNodeReference)
    ;

/*
 * OTHERWISE clause provides an alternative assertion or report when all WHEN conditions are false.
 * As ASSERT, OTHERWISE ASSERT takes an expression or a behaviour.
 */
otherwiseAssertClause
    : OTHERWISE_ASSERT (expression | behaviour)
    ;

otherwiseReportClause
    : OTHERWISE_REPORT expression
    ;
/*
 * IN clause specifies which notice types this rule applies to.
 * Format: IN * | IN ANY | IN 1, 2, 3 | IN E1, E2, X02
 * The IN clause is mandatory; use IN * or IN ANY to apply the rule to all notice types.
 */
inClause
    : IN noticeTypeList
    ;

/*
 * SCOPE clause specifies rule applicability and categorization.
 * - @PRE: rule applies only during live validation (while editing)
 * - @POST: rule applies only after submission (complete XML)
 * - #flag: categorization flag (e.g. #lawfulness), carried over to SVRL output
 * Both are optional and can appear in any order. Omitting @PRE/@POST means the rule applies in both contexts.
 */
scopeClause
    : SCOPE (scopeAnnotation flag? | flag scopeAnnotation?)
    ;

scopeAnnotation
    : PRE | POST
    ;

flag
    : HashPrefix flagName=Identifier
    ;

/*
 * Notice type list can be:
 * - Wildcard: * or ANY (applies to all notice types)
 * - Explicit list with ranges: 1-3, 10-13, 20, E1-E3, X01-X02
 */
noticeTypeList
    : (Star | ANY )                                     # anyNoticeTypes
    | noticeTypeRange (Comma noticeTypeRange)*          # explicitNoticeTypes
    ;

/*
 * A notice type range can be:
 * - Single: 1, E1, X02, CEI
 * - Range: 1-3 (expands to 1, 2, 3)
 * - Prefixed range: E1-E3 (expands to E1, E2, E3)
 * - Zero-padded range: X01-X02 (expands to X01, X02)
 *
 * Each notice subtype, numeric (1, 40) or alphanumeric (CEI, E1, T01, X02), is one NoticeSubtype token,
 * which the lexer reads in its NOTICE_SUBTYPE_LIST mode, so that a dash always separates the two ends
 * of a range.
 *
 * Validation rules (enforced by transpiler):
 * - Range endpoints must have same prefix (E1-E3 valid, E1-X02 invalid)
 * - Start must be <= end (1-3 valid, 3-1 invalid)
 * - Zero-padding is preserved from the start value
 */
noticeTypeRange
    : NoticeSubtype (Minus NoticeSubtype)?
    ;

// ================================================================
//  EFX View Templates
// ================================================================

/*
 * An EFX template-file consists of:
 * - zero or more global declarations (variables, dictionaries and functions),
 * - the body of the template, which is either:
 *   - one or more --- TEMPLATE --- sections, each declaring a callable template, followed by
 *     the main section, which then starts with its --- MAIN --- heading, or
 *   - the main section alone, with an optional --- MAIN --- heading,
 * - optional header, navigation and summary sections, each at most once, in any order.
 * The main section contains zero or more template-lines organised hierarchically using
 * python-style indentation.
 * Any variables and functions declared globally can be used in the 
 * templates in addition to the local variables declared in the 
 * template-lines which are only visible within the template-block 
 * in which they are declared.
 */
templateFile
    : includeDirective* globalDeclaration* templateBody otherSections? EOF
    ;

templateBody
    : templateSection+ mainSectionWithHeader
    | mainSection
    ;

/*
 * A template section declares a callable template: its name in the heading, its parameters on
 * the optional LET line, and what it displays in the template-lines that follow.
 * Callable templates can be reused across the templateFile by invoking them using the
 * invokeTemplate syntax.
 */
templateSection
    : TemplateSectionHeaderStart templateName=Identifier TemplateSectionHeaderEnd
      parametersDeclaration?
      templateLine+
    ;

parametersDeclaration: LET parameterList Semicolon;

mainSectionWithHeader: MainSectionHeader mainSectionLines;
mainSection: MainSectionHeader? mainSectionLines;
mainSectionLines: templateLine* | includeDirective;

otherSections
    : headerSection (navigationSection summarySection? | summarySection navigationSection?)?
    | navigationSection (headerSection summarySection? | summarySection headerSection?)?
    | summarySection (headerSection navigationSection? | navigationSection headerSection?)?
    ;

summarySection: SummarySectionHeader (templateLine* | includeDirective);
navigationSection: NavigationSectionHeader (templateLine* | includeDirective);

/*
 * The header section displays the header of the notice. A line that starts with one of the names
 * given here, as in #TITLE, displays that part of the header. These lines are written in the order
 * given here, and each one at most once. Normal lines can follow them and are displayed after them:
 * the header section has no headings and no lines that invoke a template. The heading and the
 * subheading are displayed with a heading template, the other parts with a normal template.
 */
headerSection: HeaderSectionHeader (headerSectionLines | includeDirective);
headerSectionLines
    : (HEADING headerHeadingTemplate Semicolon)?
      (SUBHEADING headerHeadingTemplate Semicolon)?
      (TITLE headerNormalTemplate Semicolon)?
      (COUNTRY headerNormalTemplate Semicolon)?
      (MAIN_CLASSIFICATION headerNormalTemplate Semicolon)?
      (MAIN_NATURE headerNormalTemplate Semicolon)?
      (FORM_TYPE headerNormalTemplate Semicolon)?
      (NOTICE_TYPE headerNormalTemplate Semicolon)?
      (PUBLICATION_NUMBER headerNormalTemplate Semicolon)?
      (OJ_ISSUE headerNormalTemplate Semicolon)?
      (PUBLICATION_DATE headerNormalTemplate Semicolon)?
      normalLine*
    ;

headerHeadingTemplate: (WITH contextDeclarationBlock)? (chooseHeadingTemplate | displayHeadingTemplate);
headerNormalTemplate: (WITH contextDeclarationBlock)? (chooseNormalTemplate | displayNormalTemplate | unlessMaskedTemplate);

/* 
 * Global-declarations allow the definition of variables, dictionaries and/or functions that can be used throughout the entire template-file.
 */
globalDeclaration
    : variableDeclaration 
    | dictionaryDeclaration 
    | functionDeclaration
    ;



dictionaryDeclaration: LET VariablePrefix dictionaryName=Identifier index=dictionaryIndexClause key=dictionaryKeyClause Semicolon;
dictionaryIndexClause: INDEX field=fieldContext;
dictionaryKeyClause: BY expression;

/* 
 * A template line contains: indentation, an optional outline-number or tag, a context-declaration, and a template.
 * Python-style indentation is used to structure the template-lines hierarchically.
 * The context-declaration part specifies the XML element(s) that will trigger the generation 
 * of output for this template-line. The template-line will appear in the final output as many 
 * times as the number of XML elements matched by the context-declaration.
 * Furthermore, all the expression-blocks in the template part of this template-line will
 * be evaluated relative to the context indicated by the context-declaration.
 *
 * A template line either displays a template in each of its alternatives, or invokes a template
 * in each of them. The template that a line invokes is displayed in the place of that line, so the
 * line has no outline-number or tag.
 *
 * A template line that has an outline-number or tag is a heading and displays a heading template.
 * A template line that starts with a bullet ('*') is a bulleted line: it displays a normal
 * template and cannot invoke a template.
 * Any other template line that displays a template displays a normal template.
 *
 * A line can also choose what it displays by whether fields that can be withheld are masked, with
 * UNLESS MASKED or WHEN MASKED: see unlessMaskedTemplate.
 */
templateLine: headingLine | bulletedLine | normalLine | invokingLine;

headingLine: indentation? (OutlineNumber | AutoOutlineNumber | NoOutlineNumber | OutlineTag) (WITH contextDeclarationBlock)? (chooseHeadingTemplate | displayHeadingTemplate) Semicolon;
bulletedLine: indentation? Bullet (WITH contextDeclarationBlock)? (chooseNormalTemplate | displayNormalTemplate | unlessMaskedTemplate) Semicolon;
normalLine: indentation? (WITH contextDeclarationBlock)? (chooseNormalTemplate | displayNormalTemplate | unlessMaskedTemplate) Semicolon;
invokingLine: indentation? (WITH contextDeclarationBlock)? (chooseInvokeTemplate | invokeTemplate) Semicolon;

indentation: Tabs | Spaces | MixedIndent;

/**
 * A template is a recursive combination of free-text, labels, expressions, links and line breaks.
 * Whitespace is significant within the template, but is ignored when present at its beginning or end.
 * Templates are matched when the lexical analyser is in TEMPLATE mode.
 *
 * In a normal template, a colon that is followed by a template fragment separates a caption from
 * it: in `Name: ${BT-00-Text}`, `Name` is the caption. That colon and the whitespace around it are
 * not displayed. A colon at the end of a normal template is displayed. A normal template has at
 * most one colon. A colon that is text is written `\:`.
 */
normalTemplate: caption=templateFragment (Colon content=templateFragment?)?;

/**
 * A heading template has no caption. Every colon in it is displayed as it is written. Only the
 * alternative that WHEN MASKED chooses has a caption in a heading (see whenMaskedTemplate).
 */
headingTemplate: templateFragment (Colon templateFragment?)*;


/*
 * A label, an expression block or a text block followed by a link block is displayed as a hyperlink.
 * A text is read one text block at a time, so a link block after a text makes a hyperlink of its
 * last text block only: in `see the notice@{...}`, only `notice` is a hyperlink. The template
 * translator joins the text blocks that follow each other back into one text.
 */
templateFragment
    : lineBreak templateFragment?                               # secondaryTemplate
    | textBlock linkBlock? templateFragment?                    # textTemplate
    | labelBlock linkBlock? templateFragment?                   # labelTemplate
    | formattedExpressionBlock linkBlock? templateFragment?     # expressionTemplate
    ;

linkBlock: StartHyperlinkBlock expression EndBlock;

/**
 * A formatted expression block displays a value formatted according to its type: a number with up to
 * 9 decimals, a date or a time in the short style, and an amount, a measure or a duration followed by
 * its unit. A calculated duration is displayed as its months, or as its days with up to 1 decimal, so
 * that 1 day and 21 hours is 1.9 days. A date-time is displayed as its date followed by its time, in
 * the same style. Any other value is displayed as it is.
 *
 * When the block contains only a field identifier, ${BT-00-Number}, or is the value of the
 * context field, $value, the field is formatted according to the type of the field; any other
 * expression, ${BT-00-Number * 2}, according to the type of its result. The field identifier is
 * listed first, so that it takes precedence over the general expression.
 *
 * Format options can follow a pipe: a number of decimals, from 0 to 9, optionally followed by the
 * keyword no-unit; one of the keywords short, medium or long; the keyword no-unit alone; or the
 * keyword no-formatting, which displays the value of a field as entered, and the value of any other
 * expression as it is, without a unit. Which options apply to which types is decided by the template
 * translator.
 */
formattedExpressionBlock
    : StartExpressionBlock FieldId formatOptions? EndBlock      # fieldExpressionBlock          // ${BT-00-Number|2}
    | StartExpressionBlock expression formatOptions? EndBlock   # computedExpressionBlock       // ${BT-00-Number * 2|2}
    | ShorthandFieldValueReferenceFromContextField              # contextFieldExpressionBlock   // $value
    ;
formatOptions
    : Pipe FormatDecimals FormatNoUnit?
    | Pipe formatStyle
    | Pipe FormatNoUnit
    | Pipe FormatNoFormatting
    ;
formatStyle: FormatShort | FormatMedium | FormatLong;

/**
 * A line-break is a newline character (\n).
 * It is used to change line in the template without changing context or indentation.
 * Any whitespace before or after the newline character is ignored.
 */
lineBreak: NewLine;

/**
 * A text block is a single token of text: free text without whitespace, whitespace, an escape
 * sequence or a character reference. It is used to add static content to the template.
 */
textBlock: Whitespace | FreeText | OtherEscapeSequence | CharacterReference;

/******************************************************************************
  Labels are matched when the lexical analyser is in LABEL mode
 ******************************************************************************/


/**
 * A label block shows a label: #{labelId} or, with a pluraliser, #{labelId;${quantity}}.
 * #value is a shortcut for the label of the value of the context field.
 */
labelBlock
    : StartLabelBlock labelId (Semicolon pluraliser)? EndBlock    # labelReference
    | ShorthandIndirectLabelReferenceFromContextField              # shorthandIndirectLabelReferenceFromContextField
    ;

/*
 * A label id has three parts: an asset type, a label type and an asset id. The asset type can be
 * left out when it can be inferred from the asset id, and then the label type can be left out too.
 * Any part can be computed by an expression block, and so can the whole label id.
 * A label type alone, as in #{name}, is a shortcut for a label of the context field or node.
 *
 * A first part computed by an expression block is the asset type, the label type or the whole
 * label id, depending on what follows it.
 */
labelId
    : AssetType Pipe labelType Pipe assetId                                   # standardLabelId                     // #{field|name|BT-00-Text}
    | LabelType Pipe (BtId | FieldId)                                         # shorthandLabelId                    // #{name|BT-00}, #{name|BT-00-Text}
    | LabelType                                                               # shorthandLabelIdFromContext         // #{name}
    | FieldId                                                                 # shorthandIndirectLabelId            // #{BT-00-Text}
    | expressionBlock (Pipe (labelType Pipe assetId | BtId | FieldId))?       # labelIdStartingWithExpressionBlock  // #{${...}}, #{${...}|name|BT-00-Text}, #{${...}|BT-00}, #{${...}|BT-00-Text}
    ;

labelType: LabelType | expressionBlock;
assetId
    : BtId                  // The assetId can be a business term identifier  
    | FieldId               // The assetId can be a field identifier
    | otherAssetId
    | expressionBlock       // The assetId can be computed by an expression
    ;

// We allow otherAssetId to be any identifier, including the ones used for AssetType or LabelType
otherAssetId: OtherAssetId | AssetType | LabelType;

pluraliser: expressionBlock;

chooseNormalTemplate
    : whenMaskedTemplate (whenNormalTemplate+ otherwiseNormalTemplate? | otherwiseNormalTemplate)
    | whenNormalTemplate+ otherwiseNormalTemplate?
    ;
chooseHeadingTemplate
    : whenMaskedTemplate (whenHeadingTemplate+ otherwiseHeadingTemplate? | otherwiseHeadingTemplate)
    | whenHeadingTemplate+ otherwiseHeadingTemplate?
    ;
chooseInvokeTemplate: whenInvokeTemplate+ otherwiseInvokeTemplate?;
displayNormalTemplate: DISPLAY normalTemplate;
displayHeadingTemplate: DISPLAY headingTemplate;
invokeTemplate: INVOKE templateName=Identifier OpenParenthesis argumentList? CloseParenthesis;

whenNormalTemplate: WHEN expression displayNormalTemplate;
whenHeadingTemplate: WHEN expression displayHeadingTemplate;
whenInvokeTemplate: WHEN expression invokeTemplate;

otherwiseNormalTemplate: OTHERWISE DISPLAY? normalTemplate;
otherwiseHeadingTemplate: OTHERWISE DISPLAY? headingTemplate;
otherwiseInvokeTemplate: OTHERWISE invokeTemplate;

/*
 * A template line can choose what it displays by whether fields that can be withheld are masked:
 * whether the notice withheld them and holds their privacy mask in the place of their value.
 * MASKED is followed by the fields, which can only be fields that can be withheld; any of them
 * masked selects the alternative. What the line displays then is a caption, followed by the
 * non-disclosure information of the fields, which the viewer displays in the place of the
 * content.
 *
 * Each field can be followed by a predicate or an index, which selects the occurrences of the
 * field that the line displays. Only these occurrences are asked whether they are masked, as when
 * a template displays the field itself: an occurrence that the line does not display, such as the
 * name of another organisation, does not hide the line.
 *   WITH ND-ReviewStatus, text:$id = BT-807-Review
 *     UNLESS MASKED BT-500-Organization-Company[OPT-200-Organization-Company == $id]
 *     DISPLAY #{field|name|BT-500-Organization-Company}: ${concat(BT-500-Organization-Company[OPT-200-Organization-Company == $id]:preferredLanguageText, ' (', $id, ')')};
 *
 * UNLESS MASKED displays a normal template unless any of the fields is masked. The template must
 * have a caption and content: when a field is masked, the line displays the caption and the
 * non-disclosure information, so the reader always knows what is not disclosed. UNLESS MASKED
 * displays a single template: it has no WHEN or OTHERWISE.
 *   WITH BT-00-Number UNLESS MASKED BT-00-Number DISPLAY #{name}: ${BT-00-Number * 2};
 *
 * WHEN MASKED is the first alternative of a line that chooses what it displays, and is followed
 * by WHEN, OTHERWISE or both. What follows its DISPLAY, if anything, is the caption.
 *   WITH BT-00-Indicator WHEN MASKED BT-00-Indicator DISPLAY #{name}
 *     WHEN BT-00-Indicator == TRUE DISPLAY #{name}: #{code|name|indicator.true};
 */
unlessMaskedTemplate: UNLESS MASKED withholdableFields DISPLAY caption=templateFragment Colon content=templateFragment;
whenMaskedTemplate: WHEN MASKED withholdableFields DISPLAY caption=templateFragment?;
withholdableFields: withholdableField (Comma withholdableField)*;
withholdableField: simpleFieldReference contextBracket?;

functionDeclaration
    : LET typeDeclaration Colon FunctionPrefix functionName=Identifier
      OpenParenthesis parameterList? CloseParenthesis Assignment expression Semicolon
    ;
