# User-wide instructions

<!-- Generated from devvm/files/CLAUDE.md on every boot. Edit it there; changes made here are lost on restart. -->

- When linking to an HTML page in a GitHub repo, prepend `https://htmlpreview.github.io/?` to the GitHub URL so the page renders instead of showing its source, e.g. `https://htmlpreview.github.io/?https://github.com/owner/repo/blob/main/page.html`.
- Never bypass a git hook with `--no-verify` (or `-n`) unless the user asks for it. If a hook blocks a commit, such as the betterleaks secret scan, fix the cause; if it looks like a false positive, tell the user and ask before adding a `betterleaks:allow` comment or a `.betterleaksignore` entry.
- Until January 2027, GitHub Actions is out of credits for private repos and won't start their CI jobs; CI on public repos works. After a push to a private repo, don't wait for, watch or poll CI, and don't treat "account payments have failed" as a code problem. Rely on the local checks, and say that CI did not run. Remove this line once private CI works again.
