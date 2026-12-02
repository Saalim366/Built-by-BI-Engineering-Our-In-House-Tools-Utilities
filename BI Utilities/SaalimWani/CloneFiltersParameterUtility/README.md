# Clone Filters / Parameters Utility

Use [CloneFiltersParameterUtility.rdl](CloneFiltersParameterUtility.rdl) to copy selected parameters or filters from a standard CORE report to a custom CORE report. The source and target pickers list non-invoice reports.

## Run the utility

Open the utility in the CORE report viewer for the intended company. It uses the CORE SQL connection supplied through the hidden `pConnectionString` parameter. Cloning requires write access to the CORE report configuration.

| Field in the viewer | What to select |
| --- | --- |
| **1. Standard report** | The standard report to copy from. |
| **2. Custom report** | The custom report that will receive the selected items. |
| **3. Select items to clone** | Select one or more items from the source. A selection is required to enable cloning. The list marks items **READY TO CLONE** or **ALREADY EXISTS** and shows their source visibility. |
| **4. Preview / Clone** | Start with **Preview only - no changes**, then choose **Clone selected items now** when ready. |

1. Select the source, target, and item type, then choose the items you want to copy.
2. Keep **Preview only - no changes** selected and click **View Report**. Check the selected items, their source visibility, and what already exists on the target.
3. Choose **Clone selected items now** and click **View Report** again. The status banner reports how many items were cloned and how many selected items already existed and were skipped. Newly added rows show **CLONED**.
4. Reopen the custom report in CORE to verify the copied items under **Set Display Options** or **Set Filters**.

## What gets copied

- **Parameters.** Copies the internal name, CORE label, input type, saved values, default, and visibility. The copies appear at the end of the target's parameter order. A parameter with the same internal name on the target is skipped. Verify that the target RDL defines each internal SSRS name you clone and accepts its values.
- **Filters.** The selection dropdown offers visible source filters. A copied filter uses the same filter definition, visibility, sort order, and filter level. A target filter using that definition is skipped.
