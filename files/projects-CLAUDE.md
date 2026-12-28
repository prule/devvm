# Project standards

<!-- Generated from devvm/files/projects-CLAUDE.md on every boot. Edit it there; changes made here are lost on restart. -->

These follow the engineering rules (`prule/engineering-rules`): `docs/rules/` in a repo that vendors them, otherwise `~/projects/current/engineering-rules/rules/`. If the two disagree, the engineering rules win; tell the user so this file can be fixed.

## All projects

- Before reporting work as done, run `./run verify`, then `sonar-check`, and fix what fails.
- To list SonarQube issues beyond what `sonar-check` prints, query the API with no login: `curl -s "http://localhost:9000/api/issues/search?components=<project key>&resolved=false&ps=500"`. The key is `sonar.projectKey` in `sonar-project.properties`, otherwise the repo's directory name.
- Every repo has an executable `./run` with the standard tasks `setup`, `dev`, `build`, `test` and `verify` ("Every repo" in the rules' `core.md`). Use them rather than the tools they wrap. If a repo has no `./run`, or lacks a standard task, say so and offer to add it, modelled on `~/projects/current/engineering-rules/run`.
- A repo's agent instructions go in its root `AGENTS.md`. `CLAUDE.md` next to it holds the line `@AGENTS.md`, plus only what Claude Code alone needs. Add new instructions to `AGENTS.md`.
- Formatting and linting are part of `./run test`, with no separate step: it formats and auto-fixes first, then fails on what is left. `./run verify` only checks and never rewrites; `./run test` does the same when `CI` is set.
- Two git hooks, registered by `./run setup`. `pre-commit` formats the staged files only; `pre-push` runs `./run verify`. Use Husky + lint-staged where there is a `package.json`, otherwise native hooks in `.githooks/` (`core.hooksPath`), whose `pre-commit` also calls `devvm-secret-scan`. CI runs `./run verify`, never the tools directly.
- Write commit messages as [Conventional Commits](https://www.conventionalcommits.org/): `type(scope): summary`, e.g. `feat: add dev command`, `fix(proxy): route port 5187`. Mark breaking changes with `!` or a `BREAKING CHANGE:` footer.
- Duplicated code fails the build like a lint violation: CPD at 100 tokens in a JVM build, jscpd with `threshold` 0 in a repo with a `package.json` (an existing repo: today's percentage). Exclude generated code and tests. `sonar-check`'s gate (3% duplication in new code) stays as the cross-language backstop, but it runs only locally and only on demand.
- Pin dependency versions (no floating ranges) and let Renovate bump them. `renovate.json` extends `github>prule/renovate-config`, or its `:node` or `:java` preset.
- Shell scripts pass `shellcheck` and Dockerfiles pass `hadolint`, at every severity.
- In-app feedback (the rules' `app.md`) goes to one shared Google Form, "App feedback". POST form-encoded to `https://docs.google.com/forms/d/e/1FAIpQLSeps5i99iOC_4nUHMjV1UN_5wZwYiBmNUn2GZkFKftdfCaUJw/formResponse` with `entry.1110684748` app name, `entry.453646121` version, `entry.728029446` build, `entry.1447915239` message, `entry.1551617301` email (optional). All fields are free text, so a new app needs no change to the form.
- Every repo's own GitHub secret scanning with push protection is on (Settings → Advanced Security). Remind the user if a repo you work on does not have it.

## Java and Kotlin

- Build with Gradle (Kotlin DSL) through `./gradlew`, never a system Gradle and never Maven.
- Format with Spotless: google-java-format for Java, ktfmt for Kotlin, `flexmark()` for Markdown. `./run test` calls `spotlessApply`; no Gradle task depends on it, so `check` never rewrites.
- Java: Error Prone, NullAway (JSpecify `@NullMarked` in every `package-info.java`) and PMD. Kotlin: detekt. CPD for both. All fail the build.

## JavaScript and TypeScript

- Always use `pnpm` instead of `npm`: `pnpm install`, `pnpm run <script>`, `pnpm exec <command>`. Do not run `npm` or `npx`.
- The root `package.json` sets `"packageManager": "pnpm@<version>"` and `"devEngines": {"packageManager": {"name": "pnpm", "onFail": "error"}}`, so `npm install` fails in the repo on any machine.
- Lint with oxlint and format with Prettier; `tsconfig` has `"strict": true` and `"noUncheckedIndexedAccess": true`.
- The `test` script fixes first, then tests, e.g. `oxlint --fix && prettier --write . && jscpd . && vitest run`, and a check-only `lint` script (`oxlint && prettier --check . && jscpd .`) is part of `verify`. Do not rely on a `pretest` script: pnpm may not run pre/post scripts.
- Run `pnpm audit` after adding a dependency, and do not leave high or critical findings.
