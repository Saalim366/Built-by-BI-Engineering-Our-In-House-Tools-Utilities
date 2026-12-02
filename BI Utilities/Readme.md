This repository contains SSRS utilities that simplify custom report development in BQE CORE. They automate common report setup and parameter changes, including the SQL required, so you can make updates without writing complex queries by hand.

| Utility | What it does | Base report |
| --- | --- | --- |
| **Add Report Filters** | Copies an existing filter from a standard report to one or more custom reports. | Time Details |
| **Add Report Display Options** | Adds or updates display parameters, choices, and defaults. It can also copy or synchronize parameters across reports. | Time Details |
| **CloneFiltersParameterUtility** | Previews and copies selected filters or parameters from a standard report to a custom report. | Any eligible standard report |
| **Custom Report Visibility Manager** | Previews and applies visibility changes to selected filters or parameters on a custom report. | Any eligible custom report |
| **Display Options Utility** | Creates display parameters, manages dropdown choices, renames labels, and changes parameter visibility. | Any eligible custom report |

Walkthrough videos are also included to help you use the utilities.

**Note:** After running a utility, refresh the target report’s webpage for the best results. This helps account for limitations in SSRS reports.