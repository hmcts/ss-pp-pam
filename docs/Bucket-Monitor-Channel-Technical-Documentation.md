# PAM | AUTO | Bucket Monitor Channel (DEV) — Technical Documentation

## Flow purpose
Monitors Planner tasks and buckets, keeps Dataverse state aligned, logs real bucket moves, and triggers the child approval-card flow only when needed.

---

## Trigger and runtime behavior

### `Recurrence`
- Schedule: every 5 minutes (evaluated recurrence).
- Concurrency: 1 run at a time.
- Purpose: predictable polling with no overlapping monitor runs.

---

## Configuration

### `Compose_|_Config`
Central runtime config object:
- `groupId`
- `planId`
- `channelId`
- `plannerUrlBase`
- `maxReminders`
- `staleApprovalHours`
- `reSendTime`

Purpose:
- single place for monitor + child-flow settings used in expressions.

---

## Main execution scope

### `Scope_|_Try`
Contains all core logic. If it fails/times out, failure handling runs after it.

---

## Data collection

### `List_Planner_Buckets`
Gets all Planner buckets for configured plan.

### `List_Planner_Tasks`
Gets all Planner tasks for configured plan.

### `List_rows_|_DV_Buckets`
Gets Dataverse bucket rows (`hmctscom_plannerbuckets`) for the plan, including:
- bucket id/name
- approval flag
- approver email
- approved/rejected linked buckets (expanded)

### `List_rows_|_Task_States`
Gets Dataverse task-state rows (`hmctscom_plannertaskstates`) for the plan.

---

## In-memory indexing and filtering

### `Select_|_State_Keys`
Builds keys: `taskId|currentBucketId` from state rows.

### `Filter_|_Approval_Buckets`
Keeps only Dataverse buckets marked as approval buckets (`hmctscom_approvalbucket = 1`).

### `Select_|_Approval_Bucket_Ids`
Extracts approval bucket IDs for fast membership checks.

### `Filter_|_Stale_States`
Finds task states where `lastchecked` is older than:
- `utcNow() - staleApprovalHours`

### `Select_|_Stale_Keys`
Builds stale keys: `taskId|currentBucketId`.

### `Filter_|_Tasks_To_Process`
Selects Planner tasks to process when either:
1. task/bucket pair is new or changed (`taskId|bucketId` not in state keys), or
2. task is in approval bucket and the matching state is stale.

---

## Per-task processing

### `For_each_Task_To_Process`
Loops selected tasks with concurrency 10.

For each task:

### `Filter_|_State_Row`
Find existing task-state row by `taskId`.

### `Filter_|_DV_Bucket_Row`
Find Dataverse bucket row for current Planner bucket.

### `Filter_|_Planner_Bucket`
Find Planner bucket metadata for current bucket id.

### `Compose_|_Task_Context`
Builds normalized context:
- `stateId`
- `fromBucketId/name`
- `toBucketId/name`
- `bucketChanged`
- `needsApproval`

`needsApproval` is true only when:
- bucket is approval bucket
- approved and rejected target buckets are configured
- task is not completed (`percentComplete < 100`)

---

## Task state upsert

### `Condition_|_State_Row_Exists`
If state row exists:
- `Update_a_row_|_Task_State`
  - updates current bucket, task title, plan id, `lastchecked=utcNow()`

Else:
- `Add_a_new_row_|_Task_State`
  - creates state row
- `Update_a_task_(V2)`
  - updates Planner task categories (`category4=true`) for initial normalization

### `Compose_|_State_Row_Id`
Resolves effective state row id:
- existing `stateId` or newly created row id.

---

## Bucket move history

### `Condition_|_Bucket_Changed`
If `bucketChanged == true`:
- `Add_a_new_row_|_Task_History`
  - writes move history (`hmctscom_plannertaskhistories`)
  - sets `detectedat=utcNow()`
  - uses name:
    - `First seen in <bucket>` if previous bucket empty
    - `Moved to <bucket>` otherwise

---

## Approval-card trigger

### `Condition_|_Needs_Approval_Card`
If `needsApproval == true`:

#### `Compose_|_Approval_Payload`
Builds payload for child flow including:
- task/plan ids and title
- generated Planner URL
- group/channel ids
- approver email (trimmed)
- current approval bucket id/name
- approve/reject target bucket ids/names
- flags for whether next bucket is itself an approval stage
- `stateRowId`
- `maxReminders`
- `reSendTime`

#### `Run_a_Child_Flow_|_Approval_Card_Handler`
Calls child workflow (`d6057e45-796f-4d01-b054-4618a316196a`) with:
- body `{ "text": string(payload) }`

---

## Bucket master-data sync

After task loop:

### `Select_|_DV_Bucket_Ids`
Extracts Dataverse bucket IDs.

### `Select_|_DV_Bucket_Keys`
Builds keys: `bucketId|bucketName`.

### `Filter_|_New_Buckets`
Planner buckets not present in Dataverse.

### `For_each_New_Bucket` (concurrency 5)
Creates missing Dataverse bucket rows.

### `Filter_|_Renamed_Buckets`
Buckets where id exists but name changed.

### `For_each_Renamed_Bucket` (concurrency 5)
- finds Dataverse row by bucket id
- updates Dataverse bucket name to Planner name

### `Compose_|_Run_Summary`
Outputs summary counts:
- total planner tasks
- tasks processed
- new buckets
- renamed buckets

---

## Error handling

### `Filter_|_Failed_Actions`
Runs when `Scope_|_Try` failed or timed out.
Filters failed child actions from `result('Scope_|_Try')`.

### `Terminate_|_Failed`
Terminates run as Failed with:
- code: `BucketMonitorFailed`
- message: `<failing action name>: <error message>`

Purpose:
- clear, explicit run failure with root failing action surfaced.

---

## Key behavior summary
- Polls every 5 minutes, single run concurrency.
- Reads Planner + Dataverse once per run and processes in memory.
- Processes only changed or stale-approval tasks.
- Upserts state rows for every relevant task.
- Logs only real bucket transitions.
- Triggers approval child flow only for valid approval-stage tasks.
- Syncs bucket catalog (new + renamed buckets).
- Fails explicitly with action-level error context.