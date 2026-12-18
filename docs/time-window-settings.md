# Time Window Settings

## How the check works (same for any option)

In the child flow, before each card:

1. **Work out local time**  
   `convertFromUtc(utcNow(), timeZone)` gives the current local time and handles UK clock changes (GMT/BST).

2. **Check the window**  
   If it’s a working day and the hour is between start and end, post the card now.

3. **Otherwise, wait**  
   Compute the next allowed slot (today at 08:00, or next working day at 08:00) and pause with **Delay until**.  
   Unlike timeout, **Delay until** accepts expressions, so the earlier error does not apply.

4. **Avoid duplicate handlers**  
   Before delaying, set task record `last-checked` to that future slot.  
   Otherwise, an overnight pause can look stale to the monitor (for example with `staleApprovalHours = 1`) and trigger a second handler.  
   With `last-checked` set ahead, monitor waits until slot + `staleApprovalHours`.

Approvers can still click Approve/Reject outside the window on cards they already have.  
The window controls only **when cards are sent**.

---

## Where to store the window

| Option | Where it lives | Pros | Cons |
|---|---|---|---|
| A. Flow settings step | `Compose_|_Config` in each monitor (like `reSendTime`) | Quickest, no table changes | Changing it means editing the flow; DEV/TEST sync is manual |
| B. Plan table | New columns on the Plan row | One window per team/plan; editable in app without redeploy; plan row already exists from initial ingest | One window for all approval stages in the plan |
| C. Bucket table | New columns on each approval bucket | Each approval stage can have different hours; fits existing per-bucket approver setup | More data entry; each approval bucket needs values or fallback |
| D. Plan default + bucket override | Columns on both; use bucket value, else plan value, else built-in default | Covers both cases; most buckets can stay empty | Slightly more setup and logic |
| E. Solution environment variables | Environment vars in solution | Different values per DEV/TEST/PROD; deployment-friendly | One value per environment, not per plan; changes need admin access |

---

## Recommendation: **B (Plan level)**, designed so **D** can be added later

- Working hours belong to the team, and the plan is the team.
- Monitor already filters by `planId`; reading the plan row is one extra lookup per run.
- Values can be added to payload next to `reSendTime`.
- If a stage later needs different hours (for example, another timezone), bucket-level overrides can be added with minimal impact.

While doing this, you could also move `reSendTime`, `maxReminders`, and `staleApprovalHours` to the Plan row to remove duplicated DEV/TEST config steps.

---

## Suggested Plan table columns

| Column | Type | Example | Notes |
|---|---|---|---|
| `hmctscom_cardwindowstart` | Whole number (0–23) | `8` | First hour a card can be sent |
| `hmctscom_cardwindowend` | Whole number (0–24) | `18` | No card sent from this hour onward |
| `hmctscom_timezone` | Text | `GMT Standard Time` | Windows timezone name expected by `convertFromUtc`; handles GMT/BST |
| `hmctscom_workingdays` | Text (or multi-select choice) | `1,2,3,4,5` | `0 = Sunday` … `6 = Saturday` |

If you need half-hours (for example `08:30`), store **minutes after midnight** instead (for example `510` and `1080`).