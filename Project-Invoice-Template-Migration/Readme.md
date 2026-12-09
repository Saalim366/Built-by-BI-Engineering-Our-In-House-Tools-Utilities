# Project Invoice Template Migration Utility

Back up **Standard, Joint, and Manual invoice-template assignments** from the pilot company and restore them after final migration in BQE CORE.

The utility matches **ProjectID and template names**, so it works even when internal project and template GUIDs change. It avoids manually recreating assignments across hundreds or thousands of projects.

## Files

| File | Purpose |
| --- | --- |
| `ProjectInvoiceTemplate_AssignmentExport.rdl` | Exports the pilot company's assignments to CSV. |
| `Build_Restore_Report.html` | Converts that CSV into a company-specific restore RDL, locally in your browser. |
| `ProjectInvoiceTemplate_AssignmentRestore_Template.rdl` | Developer reference template, already bundled inside the HTML converter. Do not upload this empty template to restore assignments. |

No PowerShell or separate SQL script is required. The generated restore RDL contains the saved mapping as JSON and the restore SQL.

## Before you start

Test in a non-production company and keep an approved database backup. Use the company's approved report connection and permissions. The final company must contain the required projects and invoice templates with matching ProjectIDs and template names.

## How to use

### 1. Export from the pilot company

1. Select the correct pilot company and upload/open `ProjectInvoiceTemplate_AssignmentExport.rdl`.
2. Run the report and verify the company name and assignments. Resolve any blocked messages.
3. Select **Export > CSV** and preserve the original file unchanged.

The CSV contains six columns:

```text
ProjectID,StandardTemplateName,JointTemplateName,ManualTemplateName,CompanyName,BackupTakenAt
```

Use the CSV export, not Excel. Re-export older four-column backups. `BackupTakenAt` records the snapshot time in UTC.

### 2. Generate the restore RDL

1. Open `Build_Restore_Report.html` in Edge or Chrome.
2. Select the CSV and review the company, backup time, and assignment counts.
3. Enter a company-specific filename and click **Download restore RDL**.
4. Keep both the generated RDL and original CSV in approved backup storage.

The converter runs locally and does not connect to or update the database.

### 3. Preview after final migration (

1. Select the correct final company and upload the **generated restore RDL**.
[ Steps 2-4 can be ignored]
2. Keep **Action = Preview - no changes** and **Replace different existing assignments? = No - block conflicts**.
3. Click **View Report** if required. Check the company, backup time, status, and comparison rows.
4. Resolve blocked records before applying. Uploading the file alone does not run validation.

### 4. Apply and verify

1. Enable replacement only if you intentionally want to overwrite different existing assignments.
2. Select **Action = Apply assignments**, then **View Report**.
3. Confirm the report says **Restore complete** and verify the assignments in CORE.
4. Immediately return Action to **Preview - no changes** before refreshing or exporting. Report actions can execute the query again.

## Safeguards

- **Company mismatch:** blocks all updates, including overwrite, and displays both company names. Validation runs on Preview and again inside the Apply transaction.
- **Blank company name:** blocks export with an instruction to update CORE Company Settings, instead of a dataset error.
- **Invalid mapping:** mixed company names/timestamps and missing or ambiguous project/template matches block processing. Reusing one template across multiple projects is allowed.
- **Existing values:** different assignments require explicit replacement. Blank saved roles preserve current assignments. Already-matching assignments are skipped.

Company-name matching cannot distinguish different companies with identical names. Always verify the connected company and database.

## Updating the utility

Use the latest export report and converter together. Regenerate existing restore RDLs with the updated converter; they do not update automatically. Valid six-column backups can be reused.

Reports show concise status messages and company names in **bold teal**. Commit only reusable source files and this README to Git, not customer backups, generated company-specific RDLs, or credentials.
