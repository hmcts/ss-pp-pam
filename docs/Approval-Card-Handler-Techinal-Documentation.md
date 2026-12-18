# PAM | CHILD | Approval Card Handler (DEV) — Technical Documentation

## Flow purpose
Processes approval requests for Planner tasks by sending Adaptive Cards (to approver chat or channel), waiting for a response, applying the decision, and logging/auditing outcomes.

---

## Trigger and payload

### `manual` trigger
- Trigger type: **Request / Button**
- Input: `text` (string)
- `text` contains JSON payload from the monitor flow.

### `Respond_to_a_PowerApp_or_flow`
- Immediate 200 response with:
  - `{ "status": "accepted" }`
- Purpose: parent flow does not wait for human interaction.

### `Compose_|_Payload`
- Expression: `@json(triggerBody()?['text'])`
- Purpose: parse inbound JSON string into an object used by all next steps.

---

## Variables

### `Initialize_variable_|_varAttempt`
- Type: integer
- Initial value: `0`
- Purpose: counts how many cards have been sent in this handler run.

### `Initialize_variable_|_varResponded`
- Type: boolean
- Initial value: `false`
- Purpose: loop exit flag when a valid response is received.

### `Initialize_variable_|_varResponse`
- Type: object
- Initial value: `{}`
- Purpose: stores raw Teams card response payload.

---

## Reminder loop

### `Do_until_|_Decision_Or_Reminders_Exhausted`
Loop continues until either:
- `varResponded == true`, or
- `varAttempt >= maxReminders + 1`

Loop safeguards:
- max iterations: `20`
- max duration: `P29D`

### Loop steps

#### `Increment_variable_|_varAttempt`
- Adds 1 every cycle.

#### `Update_a_row_|_Approval_Heartbeat`
- Updates `hmctscom_lastchecked = utcNow()` on task state row.
- Purpose: heartbeat so monitor knows handler is alive.

#### `Compose_|_Adaptive_Card`
- Builds full adaptive card JSON body.
- Includes:
  - dynamic title (`Approval required` or `Reminder N`)
  - task/stage/target facts
  - optional comment
  - Approve action
  - Reject action with required reason

#### `Condition_|_Has_Approver_Email`
If `approverEmail` exists:
- `Post_card_and_wait_|_Approver`
  - posts 1:1 chat card to approver
- `Set_variable_|_varResponse_Approver`
- `Set_variable_|_varResponded_Approver = true`

Else:
- `Post_card_and_wait_|_Channel`
  - posts card to team channel
- `Set_variable_|_varResponse_Channel`
- `Set_variable_|_varResponded_Channel = true`

Timeout for both card waits:
- `@{if(empty(json(triggerBody()?['text'])?['reSendTime']), 'PT2M', trim(string(json(triggerBody()?['text'])?['reSendTime'])))}`
- Meaning: uses payload `reSendTime`; fallback to `PT2M`.

#### `Compose_|_Attempt_Finished`
- Stores attempt number for diagnostics/traceability.

---

## Decision vs escalation

### `Condition_|_Decision_Received`
Branch condition: `varResponded == true`

---

## If decision received

### `Compose_|_Decision`
Normalizes response into:
- `decision` (`Approve`/`Reject`)
- `comment` (`rejectReason` or generic comment)
- `responder` (displayName, UPN, email, fallback `unknown user`)

### `Get_a_row_|_Task_State`
Reads current state row:
- `hmctscom_currentbucketid`
- `hmctscom_currentbucketname`

### `Condition_|_Still_In_Approval_Bucket`
Checks if task is still in the original approval bucket.

---

### If task is still in approval bucket (valid decision)

#### `Compose_|_Target_Bucket`
Selects target bucket by decision:
- approve -> approved bucket
- reject -> rejected bucket
Also resolves whether target is another approval stage.

#### `Update_a_row_|_Task_State_Decision`
Updates task state to target bucket.
Sets `hmctscom_lastchecked`:
- `1900-01-01T00:00:00Z` if target is another approval stage (forces quick re-pickup for next stage),
- otherwise `utcNow()`.

#### `Update_a_task_|_Move_To_Target_Bucket`
Moves Planner task to target bucket.
Also updates categories:
- `category4 = true` on approve
- `category2 = true` on reject

#### `Add_a_new_row_|_Decision_History`
Creates history record in `hmctscom_plannertaskhistories` with:
- from/to bucket
- plan/task metadata
- detected timestamp
- reviewer choice/comment
- responder info in name field

#### `Post_message_|_Decision_Outcome`
Posts channel message summarizing:
- decision
- responder
- task link/title
- from/to bucket
- optional comment

---

### If task already left approval bucket (stale response)

#### `Add_a_new_row_|_Ignored_Decision_History`
Logs ignored response instead of moving task:
- marks reviewer choice as `(ignored)`
- explains task already moved before response arrived
- records actual current bucket from state table

---

## If no decision received (reminders exhausted)

### `Update_a_row_|_Task_State_Escalated`
- Updates `hmctscom_lastchecked = utcNow()`.

### `Post_message_|_Escalation`
Posts escalation to channel:
- no decision received after `varAttempt` cards
- includes task link, approval bucket, and target approver/channel
- states a new request will be sent automatically if still waiting

---

## Key behavior summary
- Child flow always acknowledges parent immediately.
- Sends approval card to person (if configured) else channel.
- Retries via reminder loop using `reSendTime`.
- Stops on first response or on reminder exhaustion.
- Applies decision only if task is still in expected bucket.
- Ignores and logs late responses safely.
- Keeps full audit trail in history table.
- Supports multi-stage approval by forcing immediate staleness when next bucket is also approval.