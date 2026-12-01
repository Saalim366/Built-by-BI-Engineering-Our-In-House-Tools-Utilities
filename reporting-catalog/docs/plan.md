# BQE Custom Reporting — Source Control & Catalog Plan

**Owner:** Mike Steder (Architect / Security Officer)
**Status:** Draft, 2026-05-11
**Audience:** Software Engineering, CloudOps, Custom Reporting team, Data/Migration team

---

## Context

BQE's custom reporting team maintains roughly **250 standard SSRS reports** and **2,500+ customer-specific custom RDL files** (Report Definition Language — XML report definitions). These are deployed across ~2,000 customer tenant databases with **no source control, no CI/CD, and no inventory**. Authoring happens in Microsoft Report Builder; deployment is a manual upload through the BQE CORE admin portal directly into the customer's production tenant.

This creates three compounding problems:

1. **SOC 2 audit gap.** No traceability from a deployed report back to a commit, ticket, or approver. Change management evidence is informal.
2. **PII risk on dev endpoints.** Today QA restores customer databases onto laptops to test report changes.
3. **Aurora porting blocker.** ~2,750 RDLs of unknown T-SQL density. Until we have the inventory, the SQL Server → Aurora migration is operating blind on the reporting surface.

## Goal

Establish a **versioned, queryable catalog of every RDL deployed in production**, sourced authoritatively from customer tenant databases, with automated deployment from git over time. Move "log into the customer's prod tenant and upload a file" out of the workflow.

## Guardrails

Hard constraints — every milestone is reviewed against these:

- **SOC 2 Type II posture must improve, not regress.** Every milestone delivers audit-trail benefit, not just velocity.
- **No customer production data on dev endpoints.** RDLs (schema + SQL) are acceptable; customer rows are not. Synthetic data only for testing.
- **No direct production access from dev laptops.** Customer-DB access is routed through a controlled audited CloudOps host with read-only credentials scoped to the SSRS catalog DB.
- **Tenant isolation inside the catalog.** Per-customer manifests must not leak across customer boundaries in any output. Repo access scoped to reporting team + data/migration team + CloudOps admins.
- **Customer DBs are the source of truth.** Git mirrors what is actually deployed. OneDrive archives are reference material only.
- **RDLs are the authoritative artifact.** The derived catalog (JSON + SQLite) is always rebuildable from RDLs; never edited by hand.

## Milestones

### M1 — Repo Creation (Week 1)

**Lead:** Software Engineering. **Reviewer:** Security, CloudOps.

Create `reporting-catalog` in the BQE GitHub org (private, IP allowlist enforced).

Structure:

```
/custom-templates/<company_id>/       # Per-tenant custom RDLs, current revision only
/custom-manifests/<company_id>.json   # Source, harvest date, content hash, per-report inventory
/harvest-logs/<timestamp>.log         # Committed per-run audit log 
/scripts/                             # Ingest + tooling
/.github/workflows/                   # CI: catalog rebuild, lint, PR checks
/CODEOWNERS                           # reporting + data/migration + CloudEng admins
/docs/                                # Workflow, SOC 2 evidence, runbooks
```

**Resolved:** customer-id canonical form is the CORE CompanyId GUID (`company_id`).

**Deliverable:** repo with structure, README, CODEOWNERS, baseline CI workflow, access reviewed by Security.

---

### M2 — Extraction from Customer DBs (Weeks 2–6)

**Lead:** CloudOps. **Co-design / review:** Software Engineering.

Build a controlled, audited extraction process to seed and refresh the repo from production tenant DBs.

**Shape (as implemented):**

- Runs from a **CloudOps-managed host**, not from dev laptops.
- Uses **read-only credentials** for tenant enumeration (a single `SELECT` against the Host-DB) and the **SSRS SOAP API** (`ListChildren` / `GetItemDefinition`) to pull RDL definitions - never the application data DB, never any write.
- Enumerates all active/trial tenants, pulls RDL XML for each report, appends a `.rdl` extension, computes a **SHA-256 content hash**, and writes to `custom-templates/<company_id>/` plus a `custom-manifests/<company_id>.json` manifest entry.
- **Idempotent.** Re-runs produce a clean git diff only where reports actually changed.
- Emits a per-run audit log (counts, durations, errors) committed to `harvest-logs/` on success and retained host-side for 1 year.

**SOC 2 framing:** RDLs are *metadata about reports* — schema, SQL, layout. They are not customer business data. Extraction does not touch the application data tables. The risk profile is far smaller than "scrape customer business data," but the access path still needs the audited host pattern.

**Resolved during implementation:**

- RDLs live in the SSRS Catalog per report server (Type-2 catalog items); pulled via the SSRS SOAP API rather than a direct `ReportServer.dbo.Catalog` read or an admin-portal API.
- Tenant enumeration is a single read-only `SELECT` against the Host-DB, run from the CloudOps host; tenants are keyed by `company_id` (the CORE CompanyId GUID).
- Audit log: each successful run commits its log to `harvest-logs/` in the repo, where git history serves as the immutable, timestamped SOC 2 audit trail; a host-side copy is retained for 1 year as backup. No separate evidence pipeline is required.
- Business classification (`IsInvoice`, `ReportGroup`, etc.) lives in customer's CoreDB `dbo.Reports`, not the SSRS catalog. It joins to the catalog by report **name**.

**Deliverable:** extraction script + runbook, first full sweep committed, manifest schema documented, audit log integration verified.

---

### M3 — Change Workflow (Week 7)

**Lead:** Custom reporting team lead. **Drafter:** Architect.

Establish how the reporting team makes changes once reports are in git.

- Branch-per-change, Jira ticket key in branch name and commit messages.
- PR template names the **affected customer(s) explicitly** (per-customer is the default; multi-customer PRs trigger the higher-trust M4 path). SOC 2 compliance checkbox and impact summary required.
- Reviewer rotation across the reporting team enforced by CODEOWNERS.
- 2–3 walkthrough PRs against real changes to validate the flow.

**Deliverable:** workflow doc in `/docs`, three example PRs merged, reporting team trained.

---

### M4 — Deployment Automation (Months 2–4)

**Lead:** CloudOps + Software Engineering jointly.

Replace "log into the customer's prod tenant and upload" with a CI-driven deploy. The admin-portal API is believed to exist (Architect confidence based on portal design); M2 includes confirming and documenting its surface.

**Default workflow — single-customer change (the common case).**

Custom reports are narrowly scoped per customer. The default PR touches one customer's reports and deploys only to that customer's tenant.

- PR scope: one customer, one or more of their reports. Affected customer named explicitly in the PR template.
- Merge → CI validates (XML well-formed, T-SQL parseable, sub-report references resolved, parameters consistent) → automated deploy to that customer's tenant via the admin-portal API → audit log entry tied to commit SHA, Jira ticket, and approver.
- **Blast radius bounded to one customer.** Rollback = redeploy previous revision via a single CLI command tied to commit SHA.

**Higher-trust workflow — multi-customer change (the exception).**

Triggered by template updates, schema-migration follow-on changes, or fixes to standard reports that ripple to many customers. Adds:

- Explicit multi-customer impact callout in the PR template, signed off by the reporting team lead.
- **Canary rollout:** deploy to 1–3 reference tenants first, observe for an agreed soak period, then expand in cohorts.
- Manual approval gates between cohort waves until automated validation is strong enough to remove them.
- The **synthetic-tenant test harness** (the L2 effort, separately tracked) is the prerequisite that lets this path run at scale without manual cohort gates. Until L2 lands, multi-customer rollouts always have human gates between cohorts.

**Deliverable:** deploy CLI / CI job (single-customer path), canary tenant integration, multi-customer path with manual gates, rollback command, SOC 2 evidence sink, runbook.

---

### M5 — Catalog Tooling (Parallel with M2 → M4)

**Lead:** Software Engineering. **Consumers:** data/migration team, custom reporting team.

Three capabilities built on top of the repo:

**1. Parser + catalog index.** Python (`lxml` + `sqlglot` T-SQL dialect) parses every RDL on every PR, emits per-report JSON and a SQLite index. Captures data sources, datasets, stored procs called, tables/columns referenced, parameters, sub-report refs, SSRS schema version. Quarantines (does not crash on) malformed reports.

**2. Impact analysis CLI.**

- `bqe-rdl impact --proc <name>` — list reports + customers affected by a stored-procedure change.
- `bqe-rdl impact --column <Table.Column>` — same for schema changes.
- `bqe-rdl impact --report <name>` — which customers have this report.
- `bqe-rdl impact --tsql-construct <pattern>` — find reports using constructs that don't translate to PostgreSQL (direct input to Aurora porting plan).

**3. Bulk deploy to affected customers** — the higher-trust path from M4, parameterized by an impact set. Given "this schema change touches 47 customers' reports," generate a coordinated rollout plan (canary → cohorts → broad), each stage gated by approval + audit log. This is the *deliberate-friction* path — used rarely, observed closely, with the L2 test harness as the safety prerequisite for removing manual cohort gates.

**Deliverable:** CLI, SQLite catalog regenerated in CI on every push, three published query workflows for the data/migration team.

---

## Out of Scope (deliberate)

- **Synthetic-tenant test harness.** Renders RDLs against fake data in CI. Closes the PII-on-laptop SOC 2 gap. Tracked as a follow-on initiative once M2–M4 stabilize.
- **Template extraction / dedup.** Clustering similar customer RDLs into parameterized templates. Depends on M5's catalog being mature; potentially shrinks Aurora porting cost dramatically.
- **SSRS replatform.** Not active work. Revisited only if Aurora porting proves unworkable, customer demand for modern interactive reports outweighs SSRS fidelity, or licensing/platform becomes a blocker.

## Sequencing Summary

| Milestone | Lead Owner | Duration | Unlocks |
|---|---|---|---|
| M1 — Repo | Software Engineering | 1 week | M2, M3, M5 |
| M2 — Extraction | CloudOps | 4–5 weeks | M3, M4 deploy coverage, M5 catalog |
| M3 — Workflow | Reporting team | 1 week (after M2) | M4 |
| M4 — Deploy automation | CloudOps + Eng | 2–3 months | Closes SOC 2 change-management gap (single-customer path); multi-customer path gated by L2 |
| M5 — Tooling | Software Engineering | 4–6 weeks (parallel) | M5.3 bulk deploy depends on M4 |

## Open Questions

1. **Customer-id keying** — *Resolved:* the catalog is keyed by `company_id` (the CORE CompanyId GUID). Every path and manifest uses it.
2. **RDL storage in BQE CORE** — *Resolved:* RDLs are SSRS Catalog items (Type-2) per report server, pulled via the SSRS SOAP API.
3. **Admin-portal API surface** — Architect confidence is high that an RDL upload/download API exists based on the portal's design; M2 includes confirming and documenting the endpoints (list, download, upload, version, delete, audit hooks).
4. **Standard reports source of truth** — where do the 250 standard RDLs live today (reference tenant, internal authoring repo, OneDrive)?
5. **Tenant rollout strategy for M4** — canary, all-at-once, opt-in per customer?
6. **Audit log sink** — *Resolved:* committed `harvest-logs/` (git history) is the SOC 2 audit trail, with a 1-year host-side backup copy; no separate evidence pipeline needed.
7. **OneDrive archive disposition** — once git is authoritative, do we deprecate the OneDrive archive or keep it as the team's working scratch?

## Appendix: Reference artifacts in this repo

Sample RDLs committed for parser and tooling development:

- **`ISANI Phased Invoice/`** — bundle with 7 RDLs (1 main + 6 sub-reports). Demonstrates the folder-as-unit pattern; main report has 54 `ReportParameter` definitions across 10 `DataSet` blocks.
- **`VT Appraisal Performance.rdl`** — standalone report, 22 parameters.
- **`Custom Invoices and Reports Deployment on Admin portal.mp4`** — reference recording of the current manual deployment process, input to M4 design.

Three `<CommandText>` shapes are present across these samples — inline T-SQL, expression-built T-SQL (`="SELECT ..."`), and stored-proc-by-name with `<CommandType>StoredProcedure</CommandType>`. All three must be handled by the M5 parser. SSRS 2016 namespace (`http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition`) is consistent across all sampled fixtures.

---

*This plan supersedes the prior Spec Kit feature scaffolding in `.specify/`. The constitution principles captured at `.specify/memory/constitution.md` are preserved for reference; their substance is folded into the Guardrails section above.*