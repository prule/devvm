---
name: apply-project-standards
description: >
  Bring one repo in line with the standards in ~/projects/CLAUDE.md: AGENTS.md, ./run,
  lint and format inside test/verify, Spotless, Error Prone, NullAway, PMD,
  detekt, CPD, oxlint, jscpd, pinned deps, Renovate, hooks,
  shellcheck/hadolint, push protection. Use when asked to
  apply, check or align a project with the project standards.
---

# Apply project standards

The rules are in `~/projects/CLAUDE.md`, which follows the engineering rules (`docs/rules/rules/` in a repo that vendors them, otherwise `~/projects/current/engineering-rules/rules/`). This skill is the recipe for meeting them in the current repo. It does not restate them. Never edit or format the vendored `docs/rules/`.

## Steps

1. **Check.** Run `standards-check` at the repo root. Each output line is one gap; exit 0 means none. Lines starting `note:` (stderr) are not gaps.
2. **Plan.** Read the repo's build files, `package.json`s, CI workflows, `AGENTS.md` and `CLAUDE.md`. Group the gaps by the sections below. Done when every gap line has a planned fix, or a reason it does not apply (say a workspace package already linted from the root).
3. **Fix**, one section at a time, with the recipes below. After each section, run `./run test` and get it green before the next section.
4. **Existing violations.** A newly added checker (Error Prone, NullAway, PMD, detekt, CPD, jscpd, oxlint, strict TypeScript, shellcheck) usually fails on code that was already there. Fix them when there are a handful. When there are many, stop and tell the user the count per checker, and ask whether to fix them now or leave that checker out of this change. Never silence or loosen a checker to get green. Replacing an old tool (ESLint, ktlint, palantir-java-format, SpotBugs, Maven) is a migration: do each one as its own step, with the mass reformat kept apart from other changes.
5. **Verify.** `standards-check` exits 0 (or every remaining line is agreed with the user), `./run test` passes, `./run verify` passes without changing any file (`git status` is the same before and after), and `sonar-check` passes.
6. **Report.** One line per gap: fixed, skipped (why), or left for the user. Do not commit unless asked.

Pin every version you add to the newest release, looked up now (Gradle plugin portal, Maven Central, `pnpm view <pkg> version`), never from memory. Renovate keeps them current after that.

## Agent instructions

`AGENTS.md` holds the instructions, for every coding agent. `CLAUDE.md` holds the line `@AGENTS.md`, plus only what Claude Code alone needs. Keep `CLAUDE.md` even with nothing to add: Claude Code skips `AGENTS.md` when a parent folder has a `CLAUDE.md`, as `~/projects` does.

- **Only a `CLAUDE.md`:** move its text to `AGENTS.md` and leave the one line in `CLAUDE.md`. If the text has `@docs/rules/...` lines, put this sentence above them: "If your tool does not expand the `@` lines below, open and read each of those files before you start."
- **Both, with instructions in each:** merge them into `AGENTS.md`. Ask the user where they contradict each other.
- **Neither:** write a short `AGENTS.md` from what the repo shows: what it is, the `./run` tasks, gotchas, and files never to edit. Include only commands you have run.

## `./run`

If it is missing or lacks a task, model it on `~/projects/current/engineering-rules/run`. Keep it thin: each task calls the build tool's own task. `setup` installs dependencies and registers the hooks, `test` formats and then checks (check only when `CI` is set), and `verify` only checks. For Gradle:

```bash
test)
  [ -n "${CI:-}" ] || ./gradlew spotlessApply
  ./gradlew check
  ;;
verify) ./gradlew build ;;
```

With a `package.json`, `test` calls `pnpm test` and `verify` calls `pnpm run verify`.

## Gradle

Versions go in `gradle/libs.versions.toml`. A Java module's `build.gradle.kts` (or the `buildSrc` convention plugin if the repo has one):

```kotlin
import net.ltgt.gradle.errorprone.errorprone
import net.ltgt.gradle.nullaway.nullaway

plugins {
    java
    pmd
    alias(libs.plugins.cpd)         // de.aaschmid.cpd
    alias(libs.plugins.errorprone)  // net.ltgt.errorprone
    alias(libs.plugins.nullaway)    // net.ltgt.nullaway
    alias(libs.plugins.spotless)    // com.diffplug.spotless
}

dependencies {
    compileOnly(libs.jspecify)          // org.jspecify:jspecify
    errorprone(libs.errorprone.core)    // com.google.errorprone:error_prone_core
    errorprone(libs.nullaway)           // com.uber.nullaway:nullaway
}

// Each check is an error or off: Error Prone's default errors, plus NullAway on @NullMarked code.
nullaway { onlyNullMarked = true }

tasks.withType<JavaCompile>().configureEach {
    options.errorprone {
        disableAllWarnings = true
        disableWarningsInGeneratedCode = true
        nullaway { error() }
    }
}

pmd {
    toolVersion = libs.versions.pmd.get()
    isConsoleOutput = true
}

cpd {
    toolVersion = libs.versions.pmd.get()
    minimumTokenCount = 100
}

tasks.cpdCheck { exclude("**/generated/**") }

spotless {
    java { googleJavaFormat(libs.versions.google.java.format.get()) }
    kotlinGradle { ktfmt(libs.versions.ktfmt.get()).kotlinlangStyle() }
    // Leave this block out when the repo has a package.json: Prettier formats the Markdown.
    flexmark {
        target("**/*.md")
        targetExclude("docs/rules/**")
        flexmark(libs.versions.flexmark.get())
    }
}
```

Every package gets a `package-info.java` with `@NullMarked`; NullAway checks nothing without it. All the plugins hook their checks into `check` or the compiler, and CPD reads only main sources unless told otherwise. Never make a task depend on `spotlessApply`: `verify` must not rewrite files.

Kotlin modules: `kotlin { ktfmt(libs.versions.ktfmt.get()).kotlinlangStyle() }` in `spotless`, `language = "kotlin"` in `cpd`, and detekt in place of Error Prone, NullAway and PMD:

```kotlin
detekt {
    buildUponDefaultConfig = true
    config.setFrom("config/detekt/detekt.yml")
}

// `check` runs only `detekt`, which has no type information and misses `!!`.
tasks.check { dependsOn("detektMain") }
```

In `config/detekt/detekt.yml`, turn off what is not about correctness: `comments`, `complexity`, `naming` and `style`, each `{ active: false }`. On JDK 25 the plugin must be `dev.detekt` 2.x (an alpha, as of December 2026); `io.gitlab.arturbosch.detekt` 1.23 fails there. If `detektMain` fails with `Metaspace`, set `org.gradle.jvmargs=-Xmx2g -XX:MaxMetaspaceSize=1g` in `gradle.properties`.

No `./gradlew`: `gradle wrapper` once, then commit it.

A Maven or Groovy build: migrate it to the Kotlin DSL (`gradle init` converts a `pom.xml`), and compare the test count and the built artifact before deleting the old build files.

## JavaScript and TypeScript

Work at the repo root; in a pnpm workspace, add the tools once at the root with `pnpm add -D -E -w`.

- Tools: `pnpm add -D -E oxlint prettier`. Add a `.prettierignore` for build output and `docs/rules/`. `.oxlintrc.json`, plus the framework's plugin if one is used (`react`):

```json
{
  "$schema": "./node_modules/oxlint/configuration_schema.json",
  "plugins": ["typescript", "unicorn", "oxc", "vitest"],
  "categories": { "correctness": "error" },
  "ignorePatterns": ["dist/", "coverage/", "docs/rules/"]
}
```

- A repo on ESLint: `pnpm dlx @oxlint/migrate` converts a flat config. Then remove ESLint, its plugins and its config rather than run both, and report any rule that has no oxlint equivalent.
- Scripts (keep the repo's own test runner in place of `vitest run`, and add its build and e2e tests to `verify`):

```json
"lint": "oxlint && prettier --check . && tsc --noEmit && jscpd .",
"format": "oxlint --fix && prettier --write .",
"fix": "if [ -n \"$CI\" ]; then pnpm lint; else pnpm format && tsc --noEmit && jscpd .; fi",
"test": "pnpm fix && vitest run",
"verify": "pnpm lint && vitest run"
```

- Duplication: `pnpm add -D -E jscpd`, and `.jscpd.json` at the root. A new repo keeps `threshold` 0. In an existing one, run `pnpm exec jscpd .` once and set it to the percentage it reports, rounded up, so only new duplication fails; lower it as duplicates are removed. jscpd exits non-zero when duplication exceeds `threshold`.

```json
{
  "threshold": 0,
  "gitignore": true,
  "reporters": ["console"],
  "ignore": ["**/dist/**", "**/build/**", "**/coverage/**", "**/docs/rules/**", "**/*.test.*", "**/*.spec.*", "**/__tests__/**", "**/*.lock", "**/pnpm-lock.yaml"]
}
```

- `tsconfig`: `"strict": true` and `"noUncheckedIndexedAccess": true` in the config the compiler uses (`tsconfig.app.json` in a Vite project with references).
- Floating ranges: add `save-exact=true` to `.npmrc`, then set each range to the version the lockfile resolved (`pnpm ls --depth 0 --json`), and run `pnpm install`.
- An npm or yarn lockfile: delete it, `pnpm import` first if `pnpm-lock.yaml` is missing, then `pnpm install`.
- Package manager guard, root `package.json` only: set `"packageManager": "pnpm@<pnpm -v>"` and `"devEngines": {"packageManager": {"name": "pnpm", "onFail": "error"}}`. Node 25+ has no Corepack, so `packageManager` alone does not stop npm; `devEngines` makes npm fail with `EBADDEVENGINES`.

## Hooks

`pre-commit` formats the staged files and `pre-push` runs `./run verify`. Both are backstops; CI is what enforces. A repo with a `package.json` uses Husky + lint-staged. Any other repo uses native hooks: adding a `package.json` just for Husky would make Node a requirement for a hook git runs on its own.

**Husky + lint-staged:**

```bash
pnpm add -D -E -w husky lint-staged   # drop -w outside a pnpm workspace
pnpm exec husky init                  # adds the "prepare": "husky" script and .husky/pre-commit
echo "pnpm exec lint-staged" > .husky/pre-commit
echo "exec ./run verify" > .husky/pre-push
```

`lint-staged.config.mjs` at the root:

```js
export default {
  '*': 'prettier --write --ignore-unknown',
  // With a JVM backend in the same repo. A function, so lint-staged does not
  // append file names, which Gradle would read as task names:
  // '*.{java,kt,kts}': (files) =>
  //   `backend/gradlew -p backend spotlessApply -PspotlessIdeHook=${files.join(',')}`,
};
```

lint-staged re-stages only what it formatted and keeps unstaged changes out of the commit. `pnpm install` runs `prepare`, so every clone gets the hooks; `./run setup` runs `pnpm install`. Husky sets `core.hooksPath`, and the VM still scans for secrets there, from `~/.config/husky/init.sh`.

**Native hooks (no `package.json`):** `.githooks/pre-commit`, shown for the JVM. For another stack keep the shape and change the file patterns and the command (Python: `uv run ruff format` and `uv run mdformat`; Swift: `swift format --in-place`):

```bash
#!/usr/bin/env bash
# Format the staged files, and re-stage only those.
# shortcut: a partly staged file is staged whole after formatting; stage whole files if that matters.
set -euo pipefail
# core.hooksPath makes git skip .git/hooks, where the VM's secret scan lives.
if command -v devvm-secret-scan > /dev/null; then devvm-secret-scan || exit 1; fi
staged=$(git diff --cached --name-only --diff-filter=ACMR -- '*.kt' '*.kts' '*.java' '*.md')
[ -z "$staged" ] && exit 0
# spotlessIdeHook takes absolute paths, separated by commas, and formats only those files.
./gradlew spotlessApply --quiet -PspotlessIdeHook="$(echo "$staged" | sed "s|^|$PWD/|" | paste -sd, -)"
echo "$staged" | tr '\n' '\0' | xargs -0 git add --
```

`.githooks/pre-push`:

```bash
#!/usr/bin/env bash
set -euo pipefail
exec ./run verify
```

Make both executable (`chmod +x .githooks/*`). `core.hooksPath` is local config, which a clone does not carry, so `./run setup` sets it: `git config core.hooksPath .githooks`. Never set it from a Gradle task.

**CI:** the workflow runs `./run setup`, then `./run verify`, never the tools directly. Change the step if the workflow calls the build tool itself.

## Renovate

`renovate.json` at the root:

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["github>prule/renovate-config:node"]
}
```

Use `:node` with a `package.json`, `:java` for Gradle, both in a monorepo, and the bare `github>prule/renovate-config` otherwise. Keep any repo-specific `packageRules`. In a repo that vendors the rules, add `"ignorePaths": ["docs/rules/**"]`.

## Shell and Dockerfiles

Fix each `shellcheck` and `hadolint` finding in the code. Add a `# shellcheck disable=SCxxxx` or `# hadolint ignore=DLxxxx` comment only on a line that is deliberate (a demo of a defect, say), with the reason on the same line.

## Push protection

Changing a repo's settings on GitHub is outward-facing: ask the user first. On their yes:

```bash
gh api -X PATCH repos/<owner>/<repo> \
  -f 'security_and_analysis[secret_scanning][status]=enabled' \
  -f 'security_and_analysis[secret_scanning_push_protection][status]=enabled'
```

A private repo on a free plan cannot have it (`standards-check` prints a `note:`); report that, nothing to fix.
