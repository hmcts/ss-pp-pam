# HMCTS LCPT Power Platform coding standards

Source: HMCTS Low Code Platform Team, *Power Platform Coding Standards*. We follow Microsoft coding guidelines and the approved community standards. The local guidance below applies where Microsoft guidance is out of date or HMCTS environments need something special.

`<ShortName>` is `appShortName` in `solution.config.json`.

## Power Platform general

- Solution **display name**: full app name followed by the short name in brackets, e.g. `Childrens Fund Application (CFA)`. Solution **name**: the short name.
- Each solution uses the appropriate publisher for the app. Use the same publisher for every solution related to the app (e.g. Ribbon Workbench customisation solutions).
- Minimise the number of connection references deployed downstream. Consolidate them before deployment.

## Power Automate

### Naming (shared environments)

- **Flows** start with the short name: `MMT Auto Email`, `ResCase Generate document`.
- **Connection references** start with the short name: `MMT SQL`, `ResCase Dataverse`.
- **Environment variables** start with the short name: `MMT Bulk Email`, `ResCase SharePoint Site`.
- **Variables** use camelCase and start with the type: `strEmailSubject`, `intRecordId`.
- **Step names** include the connector action name: `Compose | Number of records`, `Update a row | on Fail`, `Initialise Variable | strEmailSubject as blank`.

### Documentation

- Every flow has a description of its function.
- Explain complex function expressions in the step notes.
- More complex flows have separate documentation (Microsoft Loop is useful) with at least these sections as appropriate: Description, Inputs, Outputs, How to test, Error handling, Flowchart, Function expressions.

### Ownership and connection references

- Developers build flows in the shared Dev environment under their own accounts. When development is complete, migrate flow ownership and connections to the `svc_HMCTS_LCPT_dev` service account.
- De-duplicate connection references as part of this migration, so few are deployed downstream.

## Canvas apps

- Use **named formulas** in `App.Formulas` rather than `App.OnStart`.
- Encapsulate code with **user-defined functions** in `App.Formulas`.

Recommendations (**TBC**, not rules): consider delegation limits, accessibility (GOV.UK / WCAG) and component libraries for reuse.

## Model-driven apps

- Keep search columns to a minimum in shared environments.

## Dataverse

- Display names for common tables in shared environments start with the short name: `LISR Case`, `CFA Note`.
- **Do not use Dataverse plug-ins.**

## Solution versioning

Solution versions have four parts: `Major.Minor.Patch.Revision` (e.g. `1.4.2.0`).

| Part | Bump when | Examples |
| --- | --- | --- |
| **Major** | Breaking change, or an upgrade needs migration or manual steps | Removing or renaming a table, column or flow; changing a security role in a way that affects users; a data migration |
| **Minor** | New backward-compatible feature | New table, column, flow, app, screen or view |
| **Patch** | Bug fix or small tweak, no new features | Fixing a flow condition, a label, a formula |
| **Revision** | Automatic, no meaning for humans | Incremented by Dataverse on each export or import |

Rules:

- Bump Major, Minor or Patch deliberately at release time, by setting the solution version in the Power Platform Pipelines deployment pane when you deploy to the first stage (Test/UAT). Reset lower parts to 0 (e.g. `1.1.0.0`). The pipeline updates the version in Dev, so the next export brings the bump into the repo. Don't set it separately with `pac solution online-version`.
- Pick the highest level that applies. A release with a new feature and a bug fix is a Minor bump.
- Don't hand-edit the revision. Large revision numbers (e.g. `1.0.0.250`) are normal churn from exports; they are not releases.
- Each solution controls its own version. If a solution was cloned from another (base) solution, the two versions are independent and don't need to match; record the base version the clone was last taken from in the clone's README. This doesn't apply to solutions that aren't clones.
- The version in `Other/Solution.xml` should change in a PR only for a deliberate bump, or as revision churn from an export. Say which in the PR description.

## Environments and deployment

- Environments are often shared by several apps and solutions. Keep each solution's components separate, reuse existing shared connection references rather than duplicating them, and coordinate with the other solution owners before changing shared items.

- Most solutions use **DEV / TEST / PROD**; some use **DEV / SIT / TEST / PROD**. Changes are made in Dev only.
- Deploy with **Power Platform Pipelines**. Runs are manual; there is no CI. Pipeline deployments are always **upgrades** of managed solutions.
- Don't use solution layers or patches as a rule.
- **Hotfix:** create an unmanaged solution in Dev containing only the changed components (usually a JavaScript file or similar) and deploy it through each stage by pipeline. If that isn't possible, escalate to a senior developer.
- DLP and approved connectors: **TBC**.

## Quality and security

- **Solution checker (recommended):** run `pac solution check` before deployment and review the findings. It is not hooked into any pipeline. Findings don't block a release that has passed internal and external testing.
- **Security roles:** create a role per persona. Don't depend on System Administrator.
- **Data and PII:** no real case or personal data in repos, test data or exports.
- **Secrets:** **TBC**. Until agreed, never put secrets in the repo, deployment settings or flow definitions.

## Process

- **Testing approach:** test changes manually in Dev. Write the tests and their results up in `docs/testing/<feature>.md`, following `docs/testing/README.md`. Automated testing: **TBC**.
- **Release notes / changelog:** **TBC**. None are kept yet.
- **Ownership and support:** each repo's README states who owns the app and how to raise issues.

## JavaScript (web resources and client scripting)

**TBC** – to be agreed by the LCPT. Until then follow the Microsoft [model-driven apps client scripting best practices](https://learn.microsoft.com/en-us/power-apps/developer/model-driven-apps/best-practices/) and the existing conventions in the solution.

## .NET (custom code)

**TBC** – to be agreed by the LCPT. Note the local rule above: no Dataverse plug-ins. Any other .NET (e.g. PCF controls, custom connectors, external services) needs agreement with the team before it is added.

## Links

Microsoft best practice:

- [Power Automate coding guidelines](https://learn.microsoft.com/en-us/power-automate/guidance/coding-guidelines/)
- [Canvas apps coding guidelines](https://learn.microsoft.com/en-us/power-apps/guidance/coding-guidelines/overview)
- [Model-driven apps (client scripting) best practices](https://learn.microsoft.com/en-us/power-apps/developer/model-driven-apps/best-practices/)
- [Dataverse best practices](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/best-practices/)
- [Power Fx `App` object (named formulas, user-defined functions)](https://learn.microsoft.com/en-gb/power-platform/power-fx/reference/object-app)

Approved community standards:

- [Matthew Devaney: Power Apps coding standards for canvas apps](https://www.matthewdevaney.com/power-apps-coding-standards-for-canvas-apps/)
- [Matthew Devaney: Power Automate coding standards for cloud flows](https://www.matthewdevaney.com/power-automate-coding-standards-for-cloud-flows/)
