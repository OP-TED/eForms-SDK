# SDK 1.17.0-alpha.1 Release Notes
This is a pre-release of SDK 1.17.0, for testing. It does not contain any backwards incompatible changes: software that was able to use version 1.16.1 should also be able to use this version.

### Updates to business rules
* Addition of 99 rules from the eForms Metadata Database, which appear as 1,430 rule identifiers across the notice subtypes. Most of them check that:
	* a code is not used more than once in a field that holds several codes, such as 'Additional classification' (BT-263);
	* the main classification (BT-262) and the additional classification (BT-263) are different, for the procedure, the lot and the part;
	* there is no more than one buyer group leader;
	* 'EU funds programme' (BT-7220-Lot) and 'Identifier of EU funds' (BT-5010-Lot) are not given when no EU funds are involved;
	* durations and dates stay within their limits, for example more than 0 days and less than 100 years.
* Correction of two rules on 'Received Submissions Statistics' (BT-13713-LotResult): they now apply only when 'Received Submissions Type' (BT-760-LotResult) is present. This correction was also released in the patch release SDK 1.16.1.
* Temporary deletion of rule BR-BT-00005-0151, as in SDK 1.16.1.

### Updates to translations
* Messages for the new rules. Some of them are not yet translated into every language.

A comprehensive list of changes between SDK 1.16.1 and SDK 1.17.0-alpha.1 can be seen at https://github.com/OP-TED/eForms-SDK/compare/1.16.1...1.17.0-alpha.1 or through the SDK Explorer https://docs.ted.europa.eu/eforms-sdk-explorer/.
