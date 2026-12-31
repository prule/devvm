# Project standards

<!-- Generated from devvm/files/projects-CLAUDE.md on every boot. Edit it there; changes made here are lost on restart. -->

Every project follows the engineering rules (`prule/engineering-rules`). A repo that vendors them loads them from its `AGENTS.md`. In any other repo, before you change code or config, read `core.md`, `security.md`, `testing.md`, `docs.md` and the stack's file (`web.md`, `jvm.md`, `python.md`, `swift.md`) in `~/projects/current/engineering-rules/rules/`.

This file adds only what the rules leave out. If the two disagree, the rules win; tell the user so this file can be fixed.

- When a repo falls short of the rules (no `./run`, no hooks, no light checks), say so and offer to fix it. The `apply-project-standards` skill has the recipes.
- Use `pnpm`, never `npm` or `npx`, which are blocked here. The root `package.json` also sets `"devEngines": {"packageManager": {"name": "pnpm", "onFail": "error"}}`, so `npm install` fails on any machine.
- Shell scripts pass `shellcheck` at every severity.
- A native `.githooks/pre-commit` also calls `devvm-secret-scan`.
- After a PR merges, delete its branch, locally and on GitHub, without asking (`gh pr merge --delete-branch`). Check first that its tip is the commit the PR merged; keep it if an open PR uses it or a checkout on it has uncommitted changes.
- To list SonarQube issues beyond what `sonar-check` prints, query the API with no login: `curl -s "http://localhost:9000/api/issues/search?components=<project key>&resolved=false&ps=500"`. The key is `sonar.projectKey` in `sonar-project.properties`, otherwise the repo's directory name.
- In-app feedback (the rules' `app.md`) goes to one shared Google Form, "App feedback". POST form-encoded to `https://docs.google.com/forms/d/e/1FAIpQLSeps5i99iOC_4nUHMjV1UN_5wZwYiBmNUn2GZkFKftdfCaUJw/formResponse` with `entry.1110684748` app name, `entry.453646121` version, `entry.728029446` build, `entry.1447915239` message, `entry.1551617301` email (optional). All fields are free text, so a new app needs no change to the form.
