# Planner Approval Manager (PAM)

Planner Approval Manager (PAM) is a Power Platform solution that monitors Microsoft Planner tasks, tracks task state/history in Dataverse, and runs approval workflows through Teams Adaptive Cards.

## What this solution does

- Ingests Planner plans, buckets, and tasks into Dataverse state tables
- Detects task bucket moves
- Triggers approval handling when tasks enter configured approval buckets
- Sends approval cards in Teams (approver chat or channel)
- Applies approval/rejection outcomes by moving tasks to target buckets
- Writes a full audit trail of state changes and decisions

## Main flows

- **PAM | MAN | Ingest tasks and buckets | INITIAL**  
  Manual bootstrap/reconciliation of plan, bucket, and task state data.

- **PAM | AUTO | Ingest tasks**  
  Automatic ingest when a new Planner task is created.

- **PAM | AUTO | Bucket Monitor Channel**  
  Recurring monitor that detects changes, updates state/history, and triggers approvals.

- **PAM | CHILD | Approval Card Handler**  
  Child flow that sends adaptive cards, handles reminders/timeouts, and applies decisions.

See: `docs/implementation.md`, `docs/Bucket-Monitor-Channel-Technical-Documentation.md`, `docs/Approval-Card-Handler-Techinal-Documentation.md`.

## Architecture and data model

Reference diagrams:

- `docs/pics/Workflow architecture diagram.png`
- `docs/pics/Monitor decision flow.png`
- `docs/pics/Approval lifecycle.png`
- `docs/pics/Data model diagram.png`

Core Dataverse tables used:

- `hmctscom_plannerplans`
- `hmctscom_plannerbuckets`
- `hmctscom_plannertaskstates`
- `hmctscom_plannertaskhistories`

## Configuration

Key runtime settings include:

- `groupId`
- `planId`
- `channelId`
- `maxReminders`
- `reSendTime`
- `staleApprovalHours`

Detailed guidance:

- `docs/settings.md`
- `docs/time-window-settings.md`

## Testing

Testing is manual in Dev and recorded per feature under:

- `docs/testing/README.md`
- `docs/testing/<feature>.md`

## Standards and conventions

Development and solution standards are documented in:

- `docs/standards.md`

## Repository notes

- Source of truth is the unmanaged solution in Dev.
- Export/unpack is handled via `scripts/export-solution.ps1`.
- Do not commit secrets, output zips, or personal/case data.