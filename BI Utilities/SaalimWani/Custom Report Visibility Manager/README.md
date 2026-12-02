# Custom Report Visibility Manager

Use [Custom Report Visibility Manager.rdl](Custom%20Report%20Visibility%20Manager.rdl) to show or hide existing display-option parameters or filters on a custom report. You can select several items in the same run.

## Run the utility

Open the utility in the CORE report viewer for the intended company. It uses the CORE SQL connection supplied through the hidden `pConnectionString` parameter. Applying changes requires write access to the CORE report configuration.

| Field in the viewer | What to select |
| --- | --- |
| **1. Select custom report** | The custom report whose settings you want to update. |
| **2. Manage** | **Parameters** for entries under **Set Display Options** or **Filters** for entries under **Set Filters**. |
| **3. Select items** | Select one or more items from the chosen list. Each item is labeled **VISIBLE** or **HIDDEN**. |
| **4. Visibility** | Choose **Show selected items** to make them visible or **Hide selected items** to hide them. The initial selection is **Show selected items**. |
| **5. Execution** | Start with **Preview changes - no changes saved**, then choose **Apply selected changes** after review. The apply option requires a report, a mode, and at least one selected item. |

1. Select the custom report and item type. Check the individual items you intend to change. For **Filters** with **Hide selected items**, leave **Select All** unchecked, as directed by the utility's on-screen guide.
2. Choose the intended visibility, keep **Preview changes - no changes saved** selected, and click **View Report**. Check the selected rows, proposed status, and counts of items that will change or already match.
3. Choose **Apply selected changes** and click **View Report** again. The banner reports how many items were shown or hidden and how many already had the requested visibility.
4. Check the saved **Visibility** column, then reopen the target report in CORE and verify the result under **Set Display Options** or **Set Filters**. To reverse a change, select the same items and apply the opposite visibility.
