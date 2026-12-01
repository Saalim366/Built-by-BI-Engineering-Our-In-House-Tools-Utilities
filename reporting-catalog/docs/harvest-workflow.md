# Harvest Workflow

Operational reference for the BQE Custom Report Template Harvester. A single click harvests custom report templates from every active and trial tenant across IAD, SYD, and YQB regions into a pull request against the `reporting-catalog` repository, with a status email summarizing the run.

## How it works

```mermaid
%%{init: {'theme':'base', 'themeVariables': {
  'primaryColor': '#ffffff',
  'primaryTextColor': '#0f172a',
  'primaryBorderColor': '#475569',
  'lineColor': '#64748b',
  'edgeLabelBackground': '#ffffff',
  'clusterBkg': '#f8fafc',
  'clusterBorder': '#cbd5e1'
}}}%%
flowchart LR
    User([Requestor])

    subgraph aws[" AWS "]
        SSM["SSM Automation Document<br/><b>BQE-RdlHarvest</b>"]
        Secrets[("Secrets Manager")]
    end

    subgraph cloudops[" CloudOps Managed Server "]
        Script["Harvester Workflow"]
    end

    subgraph core[" BQE CORE "]
        DB[("Host-DB")]
        IAD["IAD Report Servers"]
        SYD["SYD Report Servers"]
        YQB["YQB Report Server"]
    end

    subgraph out[" Outputs "]
        PR["GitHub PR<br/><b>reporting-catalog</b>"]
        Mail["Status Email"]
    end

    User ==>|"1 Execute"| SSM
    SSM ==>|"2 Trigger"| Script
    Secrets -.->|credentials| Script
    Script -->|"3 Query tenants"| DB
    Script -->|"4 Custom templates read"| IAD
    Script -->|"4 Custom templates read"| SYD
    Script -->|"4 Custom templates read"| YQB
    Script ==>|"5 Commit and open PR"| PR
    Script ==>|"6 Send notification"| Mail

    classDef awsStyle fill:#fff7ed,stroke:#c2410c,stroke-width:2px
    classDef coreStyle fill:#eff6ff,stroke:#1d4ed8,stroke-width:2px
    classDef opsStyle fill:#f0fdf4,stroke:#15803d,stroke-width:2px
    classDef outStyle fill:#faf5ff,stroke:#7e22ce,stroke-width:2px
    classDef userStyle fill:#f8fafc,stroke:#334155,stroke-width:2px

    class SSM,Secrets awsStyle
    class DB,IAD,SYD,YQB coreStyle
    class Script opsStyle
    class PR,Mail outStyle
    class User userStyle
```

## Triggering a harvest

> Harvests must be run outside business hours. Coordinate scheduling with the CloudOps team.

The SSM document is the only requestor-facing entry point for both seed and refresh runs. Running the SSM document requires access to the BQE AWS Production account. If you do not have the required access:

- [Request access through Jira](https://ops.portal.bqecore.com/servicedesk/customer/portal/1/group/9/create/2), or
- [Open a CloudOps ticket](https://ops.portal.bqecore.com/servicedesk/customer/portal/1/group/8/create/42) to have the harvest executed on your behalf.

### Console

| Step | Action |
| ---- | ------ |
| 1    | Open **Documents** in AWS Systems Manager (region: `us-east-1`) |
| 2    | Run **BQE-RdlHarvest** |
| 3    | Set **NotifyEmails** parameter to one or more `@bqe.com` addresses (comma-separated), or leave empty to skip notification |
| 4    | Click **Execute** |

### CLI / SDK

```bash
aws ssm start-automation-execution \
  --document-name "BQE-RdlHarvest" \
  --parameters "NotifyEmails=you@bqe.com,teammate@bqe.com" \
  --region us-east-1
```

### Outcomes

The SSM document confirms the harvester started and then exits; it does not stream harvester output. You will receive either a success email with a link to the PR, or a failure email naming the reason. No silent failures.

## Notes

- **Harvester source.** The script, config template, and SSM document are versioned in [`cloudops-toolkit`](https://github.com/BQE/cloudops-toolkit/tree/master/rdl-harvester).

- **Repository layout.** The harvester writes to three trees:

  - **`custom-templates/<company_id>/<bundle>/*.rdl`** - The harvested RDL
    files. The directory structure beneath each `<company_id>` mirrors the
    tenant's SSRS folder hierarchy, so the repository layout matches the
    report server.

    Since our report names almost never include a file extension, a single
    `.rdl` extension is always appended when each file is written to disk,
    producing a valid, re-uploadable RDL file. This is done unconditionally to
    keep the round-trip mapping consistent: remove the trailing `.rdl` from the
    file name to recover the original report name, which can be verified against
    the corresponding `ssrs_path` entry in that tenant's manifest.

    Report names are kept verbatim, not normalized. For example,
    `UE Phased[space][space]Invoice` and `UE Phased[space]Invoice` are two
    different reports. GitHub UI may collapse repeated spaces when rendering, so
    the two can look identical even though they are not. Collapsing whitespace would
    collide them and break the round-trip back to SSRS. Check the `name` field
    in the tenant's manifest (or `git ls-files`) to see the exact names when
    needed.

  - **`custom-manifests/<company_id>.json`** - one manifest per tenant, the
    inventory of what was harvested for that tenant and where each report came
    from in SSRS. Schema:

    ```
    {
      "schema_version": 1,
      "company_id":     "<tenant GUID>",
      "company_name":   "<tenant display name>",
      "region":         "<IAD-AWS | SYD-AWS | YQB-AWS>",
      "report_server":  "<report server that served this tenant>",
      "harvest_date":   "<UTC run timestamp, yyyy-MM-ddTHHmmssZ>",
      "templates": [
        {
          "id":             "<SSRS catalog item GUID>",
          "name":           "<report name, verbatim from SSRS>",
          "ssrs_path":      "<full verbatim SSRS catalog path>",
          "created_date":   "<UTC ISO 8601>",
          "modified_date":  "<UTC ISO 8601>",
          "content_sha256": "<hex SHA-256 of the exact RDL bytes>",
          "repo_path":      "<path to the .rdl within this repo>"
        }
      ]
    }
    ```

    `ssrs_path` is the report's exact location in SSRS, stored verbatim
    (extension or not). A push-back tool can write the template straight back
    to that path, with no reconstruction from the repository layout needed.

    `content_sha256` is the SHA-256 of the exact bytes committed for that
    template, as lowercase hex. It is tamper-evident: re-hashing any committed
    `.rdl` (`Get-FileHash -Algorithm SHA256` on Windows, `sha256sum` on Linux)
    and comparing to this value confirms the file has not changed from the harvested version.

  - **`harvest-logs/<timestamp>.log`** - the committed audit log of each
    successful run (harvest phases, per-tenant outcomes, and the run summary).
    One file per run, named by the run's UTC timestamp.

- **Cloning on Windows.** Enable git long-path support so deep tenant paths clone correctly, per-clone with:
```powershell
    git clone -c core.longpaths=true https://github.com/BQE/reporting-catalog.git
```

  Files then check out at any path length. Open them with VS Code or any long-path-aware editor; Windows Explorer double-click may fail on the deepest paths, so use your editor's file tree to open them directly.

  RDLs are marked `*.rdl -text` in `.gitattributes` so git never rewrites their line endings. `content_sha256` in each manifest is the hash of the exact bytes SSRS returned, and any conversion breaks verification.

- **Customer lookup.** Tenants (active/trial) are discovered at runtime by querying the production Host-DB. For after-the-fact lookup, each manifest at `custom-manifests/<company_id>.json` carries `company_id`, `company_name`, `region`, `harvest_date`, and `report_server` at the top level, with a `templates` array detailing each harvested RDL underneath. The `company_id` is the canonical tenant ID: everything in this catalog is keyed by it, so given a `company_id` you can jump straight to that tenant's data by swapping it into any path in the repo, e.g., `custom-templates/<company_id>/` or `custom-manifests/<company_id>.json`.

- **Retention.** The catalog is append-only. Once a custom template is harvested and committed, it stays in the repository even if the source tenant later deletes it from SSRS. Manifests reflect the current SSRS state at harvest time; the filesystem preserves everything ever harvested. Trust the manifest for "what does this tenant have now?"

- **Schedule.** On-demand only by design. The harvest is resource-intensive and runs against live production tenant servers; no recurring trigger is configured. It is read-only against SSRS and never modifies report server state.

- **Concurrency.** Only one harvest runs at a time. If a harvest is already in progress, the SSM trigger reports the task as already running and exits without starting a second instance.

- **Failure modes.** Every harvest failure is reported by email - there are no silent failures. The email names what went wrong at a high level; full detail is kept in the run log on the harvester host. If a run fails, forward the email to CloudOps.

- **Audit logs.** The single source of truth for every run. Successful runs commit the log to the PR at `harvest-logs/<timestamp>.log`, where it is retained permanently. Every run also keeps a host-side copy of its logs on the harvester (tenant counts, per-server progress, and failures - not report content), retained for 1 year before deletion. Runs that fail before reaching git exist only as this host-side copy.

## Ownership

This workflow is owned and operated by the **CloudOps** team.

For support, incidents, change requests, or questions, contact the CloudOps team at **BQEKO-CloudOps@bqe.com**, or [open a Jira ticket](https://ops.portal.bqecore.com/servicedesk/customer/portal/1/group/8/create/42).