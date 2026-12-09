# SQL Studio — RDL & SQL Formatter

Version: **1.2.4** · VS Code extension

Simplifies the development of SSRS dataset queries: open a dataset, edit readable SQL, compare changes and prepare the query for import back into its report.

## What it does

- **Open datasets:** Load a local RDL and select its dataset from a dropdown.
- **Format and clean SQL:** Format queries, comment/uncomment SSRS expressions, remove comments and compact SQL into an SSRS string.
- **Prepare development SQL:** Comment SSRS expression boundaries and add missing variable declarations with editable test values.
- **Edit in VS Code:** Save and open a named file such as `Invoice_AccountSummary.sql`, using `RdlName_DatasetName.sql`.
- **Compare changes:** Show a formatted, multiline diff against the original dataset. Comparison and import preparation read changes from the linked editor automatically.
- **Import into a report:** Restore SSRS expressions, remove formatter-added declarations and compact the query. Save a local RDL copy or replace the original with a backup. VM imports require RDL Server Explorer.

## Install and open

Requires desktop VS Code **1.85 or newer**.

1. Open Extensions (`Ctrl+Shift+X`) → **… → Install from VSIX…** and select `sql-studio-formatter-1.2.4.vsix`.
2. Reload VS Code if prompted.
3. Press `Ctrl+Shift+P` → **SQL Studio: Open Formatter**.

Local formatting works offline without Server Explorer.

## Usual workflow

1. Choose **Open RDL…** and select a dataset. Development SQL is prepared automatically.
2. Review any suggested variable types and test values, then use **Edit in VS Code**.
3. Modify the query and use **Compare with original** when needed.
4. Select **Prepare for Import** and review the formatted difference.
5. Choose **Save updated RDL as…**, or **Replace with backup**. For a report opened through Server Explorer, choose **Import to VM** instead.

**Manual formatter** provides the individual formatting, parameter-commenting and compact-string buttons.

## Important behavior

Keep the generated marker comments intact. Import removes only formatter-owned declaration blocks; place SQL you want to retain outside those blocks. The extension edits query text and does not execute SQL. New dataset fields or parameter mappings must be maintained separately in Report Builder. Shared datasets and stored-procedure definitions are outside this editing workflow.

VM import with **Server Explorer 1.1.0** has a known read-back verification issue. An uncertain result may mean the update was already applied; check and reopen the server report before another import.

---

Built by Saalim Wani (BI Engineering).
