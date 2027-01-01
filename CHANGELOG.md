# Changes since 2.0.0-alpha.7

These changes are on the `efx-2` branch and will be part of the next pre-release.

- **Date-times in EFX**: a new data type, `date-time`, for a moment given by a date field and its time field. `BT-05(b)-notice:dateTime` joins a date field or a time field with the field that `fields/fwd/fields.json` pairs it with (`timeFieldId`, `dateFieldId`), and `current-date-time()` gives the current moment. A date-time literal is written as a date without its time zone, the letter `T` and a time with its time zone, such as `2026-12-17T10:00:00Z`; `date-time(...)` reads a date-time from a text in the same form, where fractions of a second and the time zone are optional, and `text(...)` writes one in that form, with fractions of a second and a time zone only when the date-time has them. A single expression can have date-time parameters, whose values are date-time literals. A date-time minus a date-time gives a duration, and two date-times can be compared. A duration can be added to a date-time or subtracted from it, with `+` and `-` as for dates or with `add-duration` and `subtract-duration`, for example to check that a notice was sent in the last 24 hours: `BT-05(b)-notice:dateTime >= current-date-time() - P1D and BT-05(b)-notice:dateTime <= current-date-time()`. `year`, `month`, `day`, `hours`, `minutes` and `seconds` also read the parts of a date-time, in its own time zone. Templates display a date-time as its date followed by its time.
- **New data type**: `fields/fwd/data-types.json` has the data type `date-time`, which no field uses.
- **The procedure identifier** (BT-04) now belongs to the notice. Use `notice.procedureIdentifier` in place of `notice.procedure.identifier`. The field belongs to the notice and can be present without a tendering process.
- **Procurement relaunch** (`BT-634-Procedure`) now belongs to `Procedure`. Use `notice.procedure.isProcedureRelaunch` in place of `notice.tenderingProcess.isProcedureRelaunch`. The `ProcedureTenderingProcess` type and the `tenderingProcess` property on `Notice` have been removed.
- **Tendering processes** for parts and lots keep their existing properties and paths. The empty `TenderingProcess` type has been removed. `PartTenderingProcess` now has no parent, and `LotTenderingProcess` still extends it.
- **Appeal terms** now belong to the tendering terms of both lots and parts. Use `Lot.tenderingTerms.appealTerms` and `Part.tenderingTerms.appealTerms` in place of `Lot.appealTerms` and `Part.appealTerms`. The lot's appeal terms also include `reviewDeadlineDescription` (`BT-99-Lot`).
- **References with several possible targets** now point to `Section`. Choose the target before reading its properties, for example `Tender.lotReference[is LotsGroup].identifier` or `Lot.tenderingTerms.documentProviderParty[is Touchpoint].name`.
- **References to a group of lots** are now called `groupReference`. Use `GroupComposition.groupReference` in place of `GroupComposition.groupIdentifier` and `GroupFrameworkValue.groupReference` in place of `GroupFrameworkValue.lotReferences`. Both refer to one `LotsGroup`. `GroupComposition.lotReferences` still lists the individual lots.
- **Entity types in the notice composition** now match the property declarations. For example, `notice.lots.procurementScope.duration` has type `LotDuration`.
- **Main contractors** in `SubContractor.mainContractors` now resolve to `ND-Tenderer` in the subcontractor's own tendering party. Use `.mainContractors.isLeader` for their role in that party and `.mainContractors.name` for their organisation names.

## Changes in how EFX behaves

- **Validation dependencies** in `validation/dependencies.json` now include the repeatable groups that contain the fields and nodes a rule reads. This includes the subject of a semantic assertion such as `ASSERT IS NOT EMPTY`. Only repeatable groups appear as node dependencies. A non-repeatable node can still be a validation target. When a group is added or removed, use the node's `requiredBy.assert` entries to find the affected validation targets.

- **Negative durations in weeks**: `-P2W` is now negative, as `-P14D` is: added to a date or a date-time, it moves it two weeks back. Before, the toolkit lost the minus sign.
- **Values of expression parameters**: the value passed for a parameter of a single expression must have the type of the parameter, and a list is refused for a parameter that takes a single value. Before, any literal was accepted.
- **Durations of hours compare correctly**: two durations are compared by adding both to the current date and time. Before, they were added to the current date only, which dropped their hours, so a duration of 1 hour and one of 23 hours were equal.
- **Calculated durations of days**: a template displays a calculated duration of days, such as the difference between two dates or two date-times, as days with up to one decimal, so that its hours are not lost: 1 day and 21 hours is displayed as 1.9 days. Before, it was displayed as whole days. This also changes the difference between two dates in different time zones, such as winter time and summer time: 59 days and 23 hours is now displayed as 60 days, where it was displayed as 59.
- **Numbers with a number of decimals**: a number displayed with a number of decimals, such as `${BT-27-Procedure|2}`, is rounded half up, as the EFX function `round` does, and the label of its unit agrees with the rounded number. Before, a number exactly halfway was rounded to the even result: 0.125 with `|2` was displayed as 0.12, and is now displayed as 0.13. Other numbers displayed without a number of decimals are not affected.

## Changes in how EFX is written

- **Indirect labels** use double braces around the field reference. Replace `#{BT-23-Procedure}` with `#{{BT-23-Procedure}}`. A pluraliser follows the inner brace, as in `#{{BT-23-Procedure};${2}}`. Keep `#value` for the current field.
- **Direct labels** accept custom asset types and label types in the full form. Each literal part excludes spaces, tabs, line breaks, vertical bars, semicolons and braces. Use a string expression for text such as `#{auxiliary|text|${'Item 42'}}`. Short forms require a declared literal label type. Replace `#{${$type}|BT-137-Lot}` with `#{field|${$type}|BT-137-Lot}`.
- **Template names** follow the same identifier rules in declarations and after `INVOKE`. The new date-time keywords `date-time`, `dateTime` and `current-date-time` can also be template names.

# eForms SDK 2.0.0-alpha.7 release notes

SDK 2.0.0-alpha.7 is the seventh in a series of pre-releases of the upcoming eForms SDK 2.0.0, building on alpha.1 to alpha.6.

## This is a pre-release

Please be aware that **this is a pre-release version** intended to give you a chance to preview and follow the development of the next major version of the SDK.

## Objective

The goal of SDK 2 is to introduce a new version of EFX (the eForms Expression Language) that:

- enhances the template definition vocabulary to allow more accurate and user-friendly notice visualisation that is easier to maintain and share;
- improves the ability of the language to express business rules with completeness and simplicity, enabling porting of validation rules to engines other than Schematron and supporting live validation on different target platforms;
- enhances the language in ways that improve its expressiveness and readability, making it easier to write, read, maintain and interpret.

## Contents

This pre-release contains the following changes since alpha.6. The EFX language gains two clauses for template lines. Templates and rules written for alpha.6 need no change.

### EFX language

- **Lines that depend on undisclosed fields.** A template line can now name the fields it depends on that can be withheld from publication, after the new keyword MASKED. When any of them is masked, the line displays its caption followed by the non-disclosure information of these fields, instead of a result calculated from masking values.
  - `UNLESS MASKED` keeps the caption of the line: `WITH BT-541-Lot-WeightNumber UNLESS MASKED BT-541-Lot-WeightNumber DISPLAY #{name}: ${format-number(BT-541-Lot-WeightNumber, '#,##0.##')};`
  - `WHEN MASKED` is the first choice of a line that chooses what it displays, and can have a caption of its own.
  - A field named after MASKED can be followed by a predicate or an index, so that only the values the line displays are checked.

  Applications that render templates need the EFX Toolkit 2.0.0-alpha.11 or later.

### Fields

- The file of data types for the forward format (`fields/fwd/data-types.json`) is now complete. Each data type that uses a codelist names it, and each attribute has a data type. Four data types used only for attributes are added: currency, duration unit, language and measurement unit. The value of a duration is now a whole number.
- 187 fields now have a calculated value, which an application can fill in by itself. Most of them are attributes that name a codelist (126 fields) or an identifier scheme (41 fields).
- For 61 repeatable fields, the fields file now states that their values must not repeat. A few other fields have changed rules.

### Validation

- Two rules on the organisations that finance or pay for a contract (R-8KH-1QO, R-JI0-FGD) now apply to each lot result instead of each lot.
- Two rules on the statistics of received submissions (R-VXR-RRM, R-W4X-DYE) now apply only when the type of received submissions (BT-760) is given.
- The rule on the deadlines for change notices (R-ECS-9RO) is removed for now, as in SDK 1.16.1, where it is BR-BT-00005-0151. It rejected more change notices than intended.

### Translations

- 96 rule messages that were missing are added, and 7 that are no longer used are removed, in all languages.
- Two new labels for messages from external validation services.

### View templates

- **Withheld values are marked by the viewer or by the line.** The templates no longer write "undisclosed" themselves. When a line only displays a value that can be withheld from publication, the application that renders the template marks it when it is withheld. When a line does more with such a value, for example adds text to it, calculates with it or chooses what to display by it, the template uses `WHEN MASKED` or `UNLESS MASKED`: when the value is withheld, the line shows its caption and the non-disclosure information instead. Published values are shown as before. With the EFX Toolkit, this needs version 2.0.0-alpha.11 or later.
- **Buyers:** the official name shown for each buyer is now that buyer's own name. Before, every buyer showed the name of the first organisation.
- **E-mail addresses:** the templates display an e-mail address as its value and no longer build a `mailto:` link themselves. Viewers already show such a value as a link.
- The global declarations of each view template gain the template `tenderer-and-subcontractors`, which keeps draft lines about subcontractors as comments until they are ready.

### Package

- The VERSION file in the SDK package now contains the version number.

## Download

You can download the latest version of the eForms SDK from GitHub.

[![GitHub release](https://img.shields.io/github/v/release/OP-TED/eForms-SDK?include_prereleases&label=Download%20&style=flat-square)](https://github.com/OP-TED/eForms-SDK/releases)
