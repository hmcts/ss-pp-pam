# Planner Approval Manager – Implementation

This document reflects the actual behavior implemented in the exported Power Automate workflows.

## Workflows in scope

- **PAM | MAN | Ingest tasks and buckets | INITIAL** (DEV/TEST): manual bootstrap + reconciliation of plan, buckets, and task states.
- **PAM | AUTO | Ingest tasks** (DEV/TEST): auto-ingest when a new Planner task is created.
- **PAM | AUTO | Bucket Monitor Channel** (DEV/TEST): scheduled monitor for bucket moves and approval-stage routing.
- **PAM | CHILD | Approval Card Handler** (DEV/TEST): child flow that sends adaptive cards, handles reminders, and applies approval/rejection outcomes.
- **PAM | MAN | Planner Settings**: helper/diagnostic flow (lists plans and channel messages).

## Workflow architecture diagram

```mermaid
flowchart LR
    A[PAMMANIngesttasksandbucketsINITIAL] --> D[(Dataverse)]
    B[PAMAUTOIngesttasks] --> D
    C[PAMAUTOBucketMonitorChannel] --> D
    C --> E[PAMCHILDApprovalCardHandler]
    E --> F[Teams Adaptive Card]
    E --> G[Planner Task Update]
    G --> D
```

## Dataverse data model used by flows

### `hmctscom_plannerplans`
Stores known Planner plans (`hmctscom_planid`, name).

### `hmctscom_plannerbuckets`
Stores Planner buckets and approval config:
- bucket id/name
- plan id
- `hmctscom_approvalbucket` flag
- `hmctscom_approveremail`
- lookup to approved target bucket (`hmctscom_ApprovedBucket`)
- lookup to rejected target bucket (`hmctscom_RejectedBucket`)

### `hmctscom_plannertaskstates`
Stores latest known task state:
- task id/title
- current bucket id/name
- plan id
- `hmctscom_lastchecked`

### `hmctscom_plannertaskhistories`
Append-only audit trail:
- detected timestamp
- from/to bucket id/name
- task id/title
- plan id
- reviewer choice/comment (for approval decisions)

## Data model diagram

```mermaid
erDiagram
    PLANNERPLANS ||--o{ PLANNERBUCKETS : contains
    PLANNERPLANS ||--o{ PLANNERTASKSTATES : tracks
    PLANNERPLANS ||--o{ PLANNERTASKHISTORIES : logs
    PLANNERBUCKETS ||--o{ PLANNERTASKHISTORIES : from_to
    PLANNERBUCKETS ||--o{ PLANNERTASKSTATES : current
```

## End-to-end behavior

## 1) Initial ingest and reconciliation (manual)
`PAMMANIngesttasksandbucketsINITIAL`:
1. Loads Planner buckets/tasks for configured group + plan.
2. Ensures plan row exists in Dataverse.
3. Creates missing bucket rows.
4. Updates renamed bucket names.
5. Creates missing task-state rows for tasks not yet in `hmctscom_plannertaskstates`.
6. Backfills missing bucket names in task-state rows.
7. Writes run summary metrics.

Errors are surfaced by terminating the run with `IngestTasksFailed`.

## 2) New task ingest (automatic)
`PAMAUTOIngesttasks` runs on **OnNewTask_V3** trigger:
1. Resolves bucket name for the new task.
2. If state row does not exist, creates:
   - one row in `hmctscom_plannertaskstates`
   - one “First seen in …” row in `hmctscom_plannertaskhistories`
3. Applies Planner label/category4 to mark ingestion.

Errors are surfaced by terminating the run with `IngestTaskEventFailed`.

## 3) Scheduled monitoring and move detection
`PAMAUTOBucketMonitorChannel` runs on recurrence:
1. Loads Planner buckets/tasks.
2. Loads Dataverse bucket config and task states.
3. Selects tasks to process:
   - tasks not yet known in state table, or
   - stale tasks in approval buckets (`lastchecked` older than configured threshold).
4. For each task:
   - create/update task state row
   - detect bucket change
   - if changed, write history row (`Moved to ...` or `First seen in ...`)
   - if now in an approval bucket with configured approved/rejected targets and task not complete, invoke child flow.

It also syncs bucket catalog (new + renamed buckets) each run.

### Monitor decision flow

```mermaid
flowchart TD
    T[Recurrence Trigger] --> L1[List Planner Buckets/Tasks]
    L1 --> L2[List DV Buckets + Task States]
    L2 --> S{Task needs processing?}
    S -- No --> END1[Finish]
    S -- Yes --> U[Upsert Task State]
    U --> C{Bucket changed?}
    C -- No --> NEXT[Next Task]
    C -- Yes --> H[Write Task History]
    H --> A{Needs approval?}
    A -- No --> NEXT
    A -- Yes --> R[Run Child Approval Flow]
    R --> NEXT
```

Errors are surfaced by terminating the run with `BucketMonitorFailed`.

## 4) Approval card handling (child flow)
`PAMCHILDApprovalCardHandler` receives payload from monitor flow and immediately returns `accepted`, then continues asynchronously:

### Approval lifecycle

```mermaid
sequenceDiagram
    participant M as Bucket Monitor Flow
    participant C as Child Approval Flow
    participant T as Teams
    participant P as Planner
    participant D as Dataverse

    M->>C: Send approval payload
    C-->>M: accepted
    loop Reminders until response or max attempts
        C->>T: Post adaptive card (chat/channel)
        T-->>C: Response or timeout
    end
    alt Decision received and task still in approval bucket
        C->>P: Move task to approved/rejected bucket
        C->>D: Update task state + write decision history
        C->>T: Post outcome message
    else No response / stale response
        C->>D: Update heartbeat or ignored decision history
        C->>T: Post escalation/ignored notice
    end
```

1. Sends adaptive card to:
   - approver chat if `approverEmail` exists, else
   - configured Teams channel.
2. Re-sends reminders until:
   - a response is received, or
   - max reminders exhausted (`maxReminders`, `reSendTime`).
3. If response received:
   - validates task is still in the same approval bucket
   - moves task to approved/rejected target bucket
   - updates Planner labels (`category4` approved / `category2` rejected)
   - updates task state
   - writes decision history
   - posts outcome message to channel
4. If task already left approval bucket before response:
   - records ignored-decision history only.
5. If no response:
   - updates heartbeat (`lastchecked`)
   - posts escalation message to channel.

## Environment-specific configuration

DEV/TEST variants mainly differ by:
- group id
- plan id
- channel id
- recurrence evaluation interval

Core logic is the same across environments.

## Notes

- The implementation is centered on Dataverse state + history, with Planner as the source of live task position.
- Approval behavior is configuration-driven by bucket metadata in `hmctscom_plannerbuckets`.