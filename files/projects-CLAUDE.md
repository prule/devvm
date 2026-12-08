# Project standards

<!-- Generated from devvm/files/projects-CLAUDE.md on every boot. Edit it there; changes made here are lost on restart. -->

## All projects

- Before reporting work as done, run the project's tests and `sonar-check`, and fix what fails.
- To list SonarQube issues beyond what `sonar-check` prints, query the API with no login: `curl -s "http://localhost:9000/api/issues/search?components=<project key>&resolved=false&ps=500"`. The key is `sonar.projectKey` in `sonar-project.properties`, otherwise the repo's directory name.
- If the repo has an executable `./run` at its root, use it for setup, serve, build and other project tasks.
- Formatting and linting are part of the build, so the normal test command does them with no separate step: it formats and auto-fixes first, then fails on what is left. In CI (`CI` is set) it only checks, never rewrites. See Java and JavaScript below.
- A format-on-commit hook stays as a backstop: Husky + lint-staged where there is a `package.json`, a native Git hook (`core.hooksPath`) in a JVM-only repo. CI runs the same checks as the build.
- Write commit messages as [Conventional Commits](https://www.conventionalcommits.org/): `type(scope): summary`, e.g. `feat: add dev command`, `fix(proxy): route port 5187`. Mark breaking changes with `!` or a `BREAKING CHANGE:` footer.
- Every PR in a project with a version number bumps it (`package.json` `version`, `Info.plist` `CFBundleShortVersionString`, Gradle or Maven `version`) by the PR's Conventional Commit type: `fix` → patch, `feat` → minor, `!` or `BREAKING CHANGE` → major, anything else → patch. Where the platform also has a build number (`CFBundleVersion`), the build script sets it to `git describe --always --dirty` rather than anyone bumping it by hand.
- Every app has an About item in its menu (the app menu, a menu bar menu, or a web app's main menu) that shows the version, the build number and the git commit it was built from. Where the build number is the commit, show it once. It also links to the GitHub repo if the repo is public, and to the app's website if it has one.
- Duplicated code fails the build like a lint violation: CPD in a JVM build, jscpd in the scripts of a repo with a `package.json`. Set the limit (jscpd's `threshold` percentage, CPD's minimum token count) so the build passes on today's code and fails on new duplication, and exclude generated code and tests. `sonar-check`'s gate (3% duplication in new code) stays as the cross-language backstop, but it runs only locally and only on demand.
- Pin dependency versions (no floating ranges) and let Renovate bump them.
- Shell scripts pass `shellcheck`; Dockerfiles pass `hadolint`.
- Every repo's own GitHub secret scanning with push protection is on (Settings → Advanced Security). Remind the user if a repo you work on does not have it.

## Java

- Format with Spotless (google-java-format or palantir-java-format), and run PMD, CPD and SpotBugs (or Error Prone), failing the build on violations.
- Gradle: the plugins hook their checks into `check`; outside CI, also make `compileJava` depend on `spotlessApply`.
- Maven: bind `spotless:apply` to `process-sources` outside CI (a profile off when `env.CI` is set), and `spotless:check`, `pmd:check`, `pmd:cpd-check` and `spotbugs:check` to `verify`.
- Build with the wrapper (`./gradlew` or `./mvnw`), never a system Gradle or Maven.

## JavaScript and TypeScript

- Always use `pnpm` instead of `npm`: `pnpm install`, `pnpm run <script>`, `pnpm exec <command>`. Do not run `npm` or `npx`.
- The root `package.json` sets `"packageManager": "pnpm@<version>"` and `"devEngines": {"packageManager": {"name": "pnpm", "onFail": "error"}}`, so `npm install` fails in the repo on any machine.
- Lint with ESLint, or oxlint if the user prefers it, and format with Prettier; `tsconfig` has `"strict": true`.
- The `test` script fixes first, then tests, e.g. `eslint --fix . && prettier --write . && jscpd . && vitest run` (`oxlint --fix` in place of `eslint --fix` with oxlint), and a `lint` script (`eslint . && prettier --check . && jscpd .`) is what CI runs. Do not rely on a `pretest` script: pnpm may not run pre/post scripts.
- Run `pnpm audit` after adding a dependency, and do not leave high or critical findings.
