# Add Report Filters and Add Report Display Options

This folder contains [Add Report Filters .rdl](Add%20Report%20Filters%20.rdl), [Add Report Display Options .rdl](Add%20Report%20Display%20Options%20.rdl), and the [Utility.mp4 walkthrough](Utility.mp4).

## Open a utility in CORE

1. In **Report Center**, open **Select Template** and select the utility under **Custom**.
2. Choose **Configure Report**, then **Run** with **Output Format** set to **Viewer** to open the utility's parameter panel.
3. Choose an **Action**, check the prefilled fields, and enter the inputs listed below. **View Report** runs the selected action. Use **NONE** with the target report name to inspect its saved settings. Every other action writes when you click **View Report**.

The RDLs use the CORE SQL data source through the hidden `pConnectionString` parameter. Run them against the intended CORE company database with an account permitted to perform the changes. Use the exact template report names from CORE and the internal SSRS parameter names where requested.

## Add Report Filters

Copies a filter from a standard report to one or more custom reports. The new filter uses the source filter's visibility, sort order, and filter level.

| Action | Fields to fill | Result |
| --- | --- | --- |
| **NONE** | **Custom Report Name (target)** for the filter listing. | Lists the target report's filters with **Visible**, **Sort**, and **Level**. |
| **ADD FILTER TO CUSTOM REPORT** | **Custom Report Name (target)**, **Standard Report Name (source)**, **Filter Name To Add**. | Adds the named filter from the standard source. A missing source, target, or filter produces an error. A filter already present on the target also produces an error. |
| **ADD FILTER TO MULTIPLE CUSTOM REPORTS** | **Standard Report Name (source)**, **Filter Name To Add**, **Custom Reports Csv (for ADD TO MANY)**. Enter exact custom report names separated by commas, for example `Custom Report A, Custom Report B`. | Adds the filter to matching custom reports and reports how many were added or skipped because they already had it. Unmatched names are omitted from those counts. The single-target field controls the listing only in this mode. |

After running a write action, read the message above the filter table. To verify the saved result, select **NONE**, enter one affected report in **Custom Report Name (target)**, and click **View Report** again. You can also reopen that report in CORE and look under **Set Filters**. If the copied filter is hidden, the utility listing will show **Visible = False**.

**Video example (1:41).** The **Employee** filter is copied from **Employee List** to **OG Prospects**.

## Add Report Display Options

Manages the parameter settings CORE uses under **Set Display Options**. For options you add or copy, make sure the target report RDL already defines the corresponding SSRS parameter and accepts the values you configure.

| Action | Fields to fill | Result |
| --- | --- | --- |
| **NONE** | **Report Name** for the parameter listing. | Lists that report's parameter names, CORE labels, stored values, defaults, and visibility. |
| **ADD PARAMETER** | **Report Name**, **Param Name**, and **ValuesCsv** for **DROP DOWN**. Set **Type** or keep the default **DROP DOWN**. **Core Label** and **Default Value** are optional. | Creates a visible parameter. A duplicate parameter name on that report produces an error. See input types and defaults below. |
| **DELETE PARAMETER** | **Report Name**, **Param Name**. | Removes the parameter from the selected report. If you may need it again, **HIDE PARAMETER** keeps it available for **UNHIDE PARAMETER**. |
| **HIDE PARAMETER** | **Report Name**, **Param Name**. | Hides the parameter input in CORE. |
| **UNHIDE PARAMETER** | **Report Name**, **Param Name**. | Makes the parameter input visible in CORE. |
| **DELETE VALUE FROM PARAMETER** | **Report Name**, **Param Name**, **Detail Value** with the exact stored value to remove. | Removes the value. If no default remains, the first remaining value in sort order becomes the default. |
| **ADD VALUE TO PARAMETER** | **Report Name**, **Param Name**, **Detail Value** with one new value. | Appends one value. An existing value produces an error. |
| **SET DEFAULT VALUE OF PARAMETER** | **Report Name**, **Param Name**, **Detail Value** with an existing value. | Makes that value the default. |
| **RENAME VALUE OF PARAMETER** | **Report Name**, **Param Name**, **Old Value**, **New Value**. | Replaces the stored value. Enter an existing old value and a unique new value. If the RDL uses the old text in a condition, update that condition to accept the new value. |
| **CLONE PARAMETER** | **Report Name**, **Source Param Name**, **New Param Name**. **Core Label** is optional and defaults to **New Param Name**. | Copies the type, values, and default to a new, visible parameter on the same report. |
| **ADD TO MULTIPLE REPORTS** | **Param Name**, **Report Ids Csv**, and **ValuesCsv** for **DROP DOWN**. Set **Type** or keep **DROP DOWN**. **Core Label** and **Default Value** are optional. | Creates the parameter on each matching report that lacks it. The single **Report Name** controls the listing only in this mode. |
| **COPY ALL PARAMETERS FROM REPORT** | **Report Name** for the destination and **Source Report Name** for the source. | Copies parameters missing from the destination, including their values, defaults, and visibility. The result reports how many were added or skipped as already present. |
| **SYNC PARAMETER TO MULTIPLE REPORTS** | **Report Name** for the source, **Param Name**, and **Report Ids Csv** for the destinations. | Creates a missing parameter or replaces the destination's label, type, stored values, and default from the source. New entries are visible. Keep the source report out of the destination list. |

### Input types and defaults for add actions

- **DROP DOWN** uses **ValuesCsv**, for example `All,Active,Completed`. Separate values with commas.
- **CALENDAR DATE** and **BLANK TEXT BOX** supply a stored value of `1` automatically. **CHECKBOX** supplies `True,False` automatically.
- If **Core Label** is blank, CORE uses **Param Name** as the label. If **Default Value** is blank, the first stored value becomes the default. For a different default, enter one of the stored values exactly, for example `False` for an unchecked checkbox.
- **Report Ids Csv** takes comma-separated CORE report names. Unmatched names are omitted. Check each intended destination separately after a bulk run.

After clicking **View Report**, check the status message. To verify what was saved, switch to **NONE**, set **Report Name** to the affected report, and run again. Reopen the target report's **Configure Report** screen to verify the user-facing option under **Set Display Options**.

**Video example (4:21 and 5:01).** The walkthrough shows the **ADD PARAMETER** inputs for `pParentProjectStatus` on **BDG Contract Analysis at Bill Rate**, with **Root Project Status** as the CORE label and **All** as the default. It then shows the option in **Configure Report**.
