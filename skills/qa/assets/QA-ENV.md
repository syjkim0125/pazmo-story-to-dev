# QA environment

Production is never used for QA.

- Target: local | preview   <!-- where QA runs before the merge; default local -->
- Setup: <command run once before starting the app, such as installing dependencies, or "none">
- Start: <command, and how to tell it is ready>
- Stop: <command>
- Base URL: <http://localhost:PORT; the runner picks a free port when the app reads it from PORT or a flag>
- Preview: off   <!-- or: how to find the URL for a branch, and how to tell it serves a commit -->
- Database: in-memory | per-run container | shared   <!-- shared: scenarios that change data run one at a time -->
- Login: <how to sign in; which test account each check uses; never a real customer account>
- Accounts:   <!-- one row per kind of user the examples need; never write a password or token here -->
  | Kind of user | How to get it (seed command, test account name, sign-up steps) | Where its secret lives (environment variable or password manager item) |
  |---|---|---|
  | <buyer> | <`npm run seed:buyer`> | <`$QA_BUYER_PASSWORD`> |
- Test data: <how to get the state an example needs: cart, coupon, card, flag; and how to reset it>
- Payment: <sandbox and its published test cards or accounts, or "needs a person"; never a real card>
- External services: <sandbox, mock, or "needs a person">
- Needs a person: <steps an agent cannot do, such as 2FA, a real payment authentication, a real device>
- QA scripts: `qa/<slug>.sh`, run with `BASE_URL=<base URL> bash qa/<slug>.sh`; the whole run without a model: `bash qa/<slug>.run.sh`
- Browser test runner: <command such as `BASE_URL=<base URL> npx playwright test qa/<slug>.spec.ts`, or "none">
- Browser: <how a headless browser runs here, found once and reused: the package and how to load it, the browser binary, or "none">
- Quality checks: kit default   <!-- or the repository's own commands for the accessibility scan and the performance run -->

## Integration (dev)

- Auto-merge: off   <!-- the human sets "on"; an agent never turns it on -->
- Integration branch: <dev>
- Production branch: <main>
- Dev base URL: <URL>
- Dev runs the merged commit when: <how to check, e.g. GET /version returns the commit>
- Dev QA in CI: <`.github/workflows/qa-dev.yml`, with repository variables DEV_BASE_URL and DEV_VERSION_PATH, or "none">
- Dev login and test data: <same as local, or how it differs>
