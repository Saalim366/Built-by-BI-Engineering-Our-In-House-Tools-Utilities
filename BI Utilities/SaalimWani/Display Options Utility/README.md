# Display Options Utility

Use [Display Options Utility.rdl](Display%20Options%20Utility.rdl) to register a display-option parameter in CORE, manage its dropdown choices, rename its CORE label, or change its visibility. The report picker lists non-invoice custom reports.

## Run the utility

1. Open the utility in the CORE report viewer for the intended company. It uses the CORE SQL connection supplied through the hidden `pConnectionString` parameter. Saving requires write access to the CORE report configuration. The first save that hides a dropdown choice also needs permission to create the archive table and its index if they are absent.
2. In **1. Custom report**, choose the target. In **2. Action**, choose the operation and fill the fields listed below. Leave unused fields at their defaults.
3. In **3. Review / save**, choose **Preview changes (no saving)**, then click **View Report**. Review the affected choices, default, rename before/after, or current and proposed visibility, depending on the action.
4. If the preview is correct, choose **Save changes** and click **View Report** again. Check the status message and saved settings, then reopen **Set Display Options** on the custom report to verify the change.

## Fields by action

| Action | Fields to fill after selecting the custom report | What happens |
| --- | --- | --- |
| **Create parameter** | **Create only: SSRS parameter name** and **Create only: input type**. Also fill **Create / add: comma-separated values** for **Dropdown list**. **Create only: name shown in CORE** is optional. | Registers a new parameter in CORE. If the name already exists on that report, the utility displays the saved settings. |
| **Add dropdown choices** | **Existing parameter** and **Create / add: comma-separated values**. | Adds new choices and keeps the current default. Already visible choices are kept. Use **Restore hidden dropdown choices** for choices already hidden. |
| **Hide dropdown choices** | **Existing parameter** and one or more visible entries under **Choices to hide / show / rename**. | Archives the chosen values so they can be restored. Keep at least one choice visible. If the default is hidden, the first remaining visible choice becomes the default. |
| **Restore hidden dropdown choices** | **Existing parameter** and one or more hidden entries under **Choices to hide / show / rename**. | Returns the choices to their saved positions and keeps the current visible default. |
| **Rename a dropdown choice** | **Existing parameter**, exactly one visible or hidden entry under **Choices to hide / show / rename**, and **Rename only: new name**. | Replaces the stored value sent to the target report. Use a unique replacement. Commas in the replacement are treated as text. Review any report conditions that use the old value. |
| **Rename parameter display name (CORE)** | **Existing parameter** and **Rename only: new name**. | Updates the label users see in CORE. Use the label action for wording changes to the parameter itself. |
| **Hide entire parameter in CORE** | **Existing parameter**. | Hides the whole parameter input. |
| **Show entire parameter in CORE** | **Existing parameter**. | Makes the whole parameter input visible. |

## Create parameter example

1. Choose **Create parameter** and select the target custom report.
2. Enter the exact SSRS parameter name already defined in that report's RDL, for example `pDisplayMode`. Start with a letter or underscore and use only letters, numbers, and underscores.
3. Enter **Report view** as the optional name shown in CORE. A blank label uses the SSRS name.
4. Choose **Dropdown list** and enter `Summary,Detail` in **Create / add: comma-separated values**. The first choice is the default. Use unique values and leave out empty choices and trailing commas.
5. Preview the result. Confirm that **Summary** is the default, then save and verify the new option in CORE.

The other input types are **Calendar date**, **Checkbox**, and **Text box**. Leave the choices field blank for these types. CORE manages the calendar input, a new checkbox starts unchecked, and the text box takes a value when users run the target report.
