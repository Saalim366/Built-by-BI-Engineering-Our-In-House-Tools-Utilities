# Report Data Dictionaries

This folder contains documentation for BQE CORE SSRS reports, organized by report group and report name. It supports report maintenance, customization planning, and a future LLM-based report assistant.

## Folder Structure

Each report has its own folder and a JSON dictionary named after that folder:

`Reports/<Report Group>/<Report Name>/<Report Name>.json`

Example: `Reports/Pursuit/Priorities/Priorities.json`

## Dictionary Contents

- **Front End:** Available filters, filter combinations, display options, and possible values.
- **Back End:** Datasets, parameters, columns, calculations, grouping, sorting, and dependencies.
- **Supporting Information:** Report purpose, source evidence, common questions, and known gaps.

## Guidelines

- Use the shared dictionary schema consistently across reports. Newly created `{}` files are placeholders, not completed dictionaries.
- Document verified behavior and identify unknown or unverified details explicitly.
- Keep parameter mappings pending until confirmed.
- Keep dictionaries current when reports change, and review updates before committing to Git.
- Do not include credentials, connection strings, or customer-sensitive data.

## Planned LLM Use

Customers will select a standard report before asking questions. The backend should retrieve only that report's approved dictionary and explicitly linked, authorized references. Answers should cite evidence and identify missing information instead of guessing.
