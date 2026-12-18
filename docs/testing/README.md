# Manual tests

Changes are tested by hand in Dev. Write each test up here so it can be repeated, and record the results.

Use one file per feature or fix, named after it: `docs/testing/<feature>.md` (e.g. `email-signature.md`).

## What to include

- **How it works:** a short note on the behaviour under test and which components (flows, web resources, forms) provide it.
- **Before you start:** the environment, any setup (users, settings, test records) and anything not to do (e.g. don't send emails).
- **Tests:** a table of numbered tests, with steps and the expected result.
- **Results:** one dated section per test run, giving the environment, the solution and component versions tested, and a result for each test. Note anything not tested and why.

## Rules

- No names, email addresses, record IDs or real case data (see "Data and PII" in `docs/standards.md`). Describe test records instead, e.g. "a task with an email and an attachment".
- Add new results as a new dated section. Don't overwrite earlier runs.
