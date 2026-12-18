# Settings

## `staleApprovalHours`

`staleApprovalHours` is the Bucket Monitor’s **“has this approval gone quiet?”** threshold.  
It determines when the monitor sends a task that is waiting in an approval bucket back to the Approval Card Handler.

### How it works

Every 5 minutes, the monitor selects tasks to process (`Filter_|_Tasks_To_Process`).

A task is picked up if either:

1. **It’s new or moved**  
   Its current bucket does not match its task record.  
   This happens regardless of `staleApprovalHours`.

2. **It’s waiting in an approval bucket and stale**  
   Its `last-checked` time is older than `now - staleApprovalHours`.

The child flow keeps `last-checked` up to date while it runs:

| Moment | Child flow sets `last-checked` to | Effect |
|---|---|---|
| Each card sent (first card + every reminder) | `now` | Monitor leaves the task alone while a card is waiting |
| Decision: task moves to a normal bucket | `now` | Nothing more to do |
| Decision: task moves to another approval bucket | `1900-01-01` | Instantly stale, so next-stage card goes out on next monitor run |
| Reminders used up (escalation posted) | `now` | After `staleApprovalHours`, a new card cycle starts if task is still waiting |

### What this does

- **Safety net**  
  If a handler run dies (flow error, Teams outage, canceled run), card updates stop.  
  Once `last-checked` is older than `staleApprovalHours`, monitor starts a new handler, so tasks don’t stay stuck.

- **Pause after escalation**  
  After reminders are exhausted, this controls how long to wait before starting a new card round.  
  The escalation message (“A new request will be sent automatically…”) refers to this delay.

### Current TEST/DEV settings

With:

- `reSendTime = PT2M`
- `maxReminders = 3`
- `staleApprovalHours = 1`

Timeline:

- Cards at about 0, 2, 4, and 6 minutes
- Escalation at about 8 minutes
- New round starts about 1 hour after escalation, then repeats until someone decides

### Rules for setting it

- **Keep it above `reSendTime`**  
  The record refreshes only when a card is sent.  
  If `staleApprovalHours` is shorter than card wait time, monitor treats healthy waiting cards as dead and starts a second handler (duplicate cards).

- **Rule of thumb**  
  `staleApprovalHours >= reSendTime (in hours) + 2`  
  (`1` is fine for a 2-minute test)

- **Whole hours only**  
  Monitor reads this as a whole number.  
  `0.5` causes monitor run failure.  
  If you need a shorter test gap, switch this setting to minutes.

- **It also defines round-to-round gap**  
  Example production setup: `reSendTime = PT24H` and `staleApprovalHours = 26`  
  → new round starts about 26 hours after escalation.

## Reminder Gap

The reminder gap is the timeout on the two **"Post card and wait"** actions in the Approval Card Handler child flow. Both are set to `PT24H` (24 hours) in `PAMCHILDApprovalCardHandlerDEV-D6057E45-….json`:

| Action | Line | Used when |
|---|---:|---|
| `Post_card_and_wait_|_Approver` | 228 | The bucket has an approver email |
| `Post_card_and_wait_|_Channel` | 294 | No approver email, so the card goes to the channel |

Each card waits that long for an answer. If nobody answers, the flow posts the next card as a reminder.  
Change both values to keep them the same.

The format is ISO 8601:

- `PT4H` = 4 hours
- `PT30M` = 30 minutes
- `P2D` = 2 days

In the designer, open each action and go to **Settings → Action timeout**.

Two other settings work with it, both in the Bucket Monitor’s settings step (`Compose_|_Config`):

- **`maxReminders`** (currently `3`) is how many reminders follow the first card.  
  Total wait = `timeout × (maxReminders + 1)`, so `24h × 4 = 4 days` today.  
  After that, the flow posts an escalation message.

- **`staleApprovalHours`** (currently `26`) must stay a bit above the card timeout.  
  While a card is waiting, the child flow updates the task record’s `last-checked` time each time it sends a card.  
  If that time is older than `staleApprovalHours`, the monitor assumes the handler has died and starts a new one.  
  If you set it lower than the timeout, every waiting task gets a duplicate handler and duplicate cards.

Rule of thumb: `staleApprovalHours = timeout in hours + 2`.  
For a 4-hour timeout (`PT4H`), use `6`.

### Limits

- The whole wait loop has its own cap of `P29D` (29 days) and 20 rounds (line 388).  
  Keep `timeout × (maxReminders + 1)` under 29 days.
- Power Automate caps a single wait at 30 days.

## `varReSendTime`

New variable `varReSendTime`: set right after the payload is read, from `reSendTime`.  
If the parent doesn't send it (or sends it empty), it falls back to `PT2M`, so the flow behaves as before.

Both card timeouts now use this variable:

- `Post_card_and_wait_|_Approver` (line 242)
- `Post_card_and_wait_|_Channel` (line 305)

In the parent flow (**Bucket Monitor TEST**):

- Add `"reSendTime": "PT2M"` (or whatever value you want) to `Compose_|_Config`.
- Add it to `Compose_|_Approval_Payload`, next to `max...`.