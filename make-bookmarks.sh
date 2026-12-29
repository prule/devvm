#!/usr/bin/env bash
# Writes a start page with a panel per project in projects.tsv: its dev
# server(s) at http://<name>.devvm:8000/, its live deployment and its GitHub
# repo. Every route in provision/caddy.sh that no project claims gets a
# panel of its own. Projects with no dev server (apps, libraries, tools) go
# in a second section, "Other projects". It is a styled page to open (or set as Safari's
# homepage) and still a Netscape bookmarks file, one folder per project, for
# File → Import From → Bookmarks HTML File. Run on the Mac:
#
#   ./make-bookmarks.sh [out-file]   # default ~/devvm-bookmarks.html. Keep it out of
# ~/Desktop and ~/Documents: iCloud can evict files there, and Safari then has to
# download the page before a new tab can show it.
set -euo pipefail
out="${1:-$HOME/devvm-bookmarks.html}"
here="$(dirname "$0")"
caddy="$here/provision/caddy.sh"
projects="$here/projects.tsv"
{
  cat <<'HEAD'
<!DOCTYPE NETSCAPE-Bookmark-file-1>
<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">
<META NAME="viewport" CONTENT="width=device-width, initial-scale=1">
<META NAME="color-scheme" CONTENT="light dark">
<TITLE>devvm</TITLE>
<STYLE>
  :root { --bg: #f5f5f7; --card: #fff; --text: #1d1d1f; --muted: #6e6e73; --line: #e3e3e8; --hover: #f0f0f3;
    --dev: #0071e3; --live: #1f8a3b; --repo: #6e6e73; }
  @media (prefers-color-scheme: dark) {
    :root { --bg: #161618; --card: #232326; --text: #f5f5f7; --muted: #9a9aa0; --line: #34343a; --hover: #2c2c30;
      --dev: #2997ff; --live: #30d158; --repo: #9a9aa0; }
  }
  body { margin: 0; min-height: 100vh; background: var(--bg); color: var(--text);
    font: 16px/1.4 -apple-system, BlinkMacSystemFont, "SF Pro Text", system-ui, sans-serif; }
  h1 { max-width: 1080px; margin: 0 auto; padding: 72px 24px 8px; font-size: 34px; font-weight: 700; letter-spacing: -0.02em; }
  h1::after { content: "Dev servers in the VM (through Caddy on port 8000), live sites and repos"; display: block;
    margin-top: 6px; font-size: 15px; font-weight: 400; letter-spacing: 0; color: var(--muted); }
  dl, dt { margin: 0; padding: 0; }
  dl > p { display: none; } /* the bookmarks format's <p>, which would take a grid cell */
  body > dl { max-width: 1080px; margin: 0 auto; padding: 24px 24px 72px; display: grid; gap: 16px;
    grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); align-items: start; }
  body > dl > dt { background: var(--card); border: 1px solid var(--line); border-radius: 14px; padding: 16px 12px 10px; }
  h2 { max-width: 1080px; margin: 0 auto; padding: 8px 24px 0; font-size: 22px; font-weight: 700; letter-spacing: -0.01em; }
  h3 { margin: 0 8px 8px; font-size: 17px; font-weight: 600; }
  dt dl { display: grid; gap: 2px; }
  /* Link text is the label, so it is what the importer uses as the title; the host is an attribute. */
  dt dl a { display: flex; align-items: baseline; gap: 10px; padding: 7px 8px; border-radius: 8px;
    color: var(--text); text-decoration: none; font-size: 14px; font-weight: 500; white-space: nowrap; }
  dt dl a::before { content: ""; flex: none; width: 8px; height: 8px; border-radius: 50%; background: var(--c); align-self: center; }
  dt dl a::after { content: attr(data-host); margin-left: auto; min-width: 0; font: 12px ui-monospace, "SF Mono", Menlo, monospace;
    color: var(--muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  a[data-kind=dev] { --c: var(--dev); }
  a[data-kind=live] { --c: var(--live); }
  a[data-kind=repo] { --c: var(--repo); }
  dt dl a:hover { background: var(--hover); }
  dt dl a:hover::after { color: var(--c); }
  a:focus-visible { outline: 3px solid var(--dev); outline-offset: 1px; }
</STYLE>
<H1>devvm</H1>
<DL><p>
HEAD
  # Caddy names are [a-z0-9-] only. Project fields are escaped below.
  grep -o 'http://[a-z0-9-]*\.devvm' "$caddy" | sed 's#^http://##; s#\.devvm$##' | sort -u \
    | awk -F'\t' '
      function esc(s) { gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); gsub(/"/, "\\&quot;", s); return s }
      function host(u) { sub(/^[a-z]+:\/\//, "", u); sub(/\/$/, "", u); return u }
      function link(kind, href, label, h) {
        return sprintf("    <DT><A HREF=\"%s\" DATA-KIND=\"%s\" DATA-HOST=\"%s\">%s</A>\n", esc(href), kind, esc(h), esc(label))
      }
      function dev(project, n,   label) {   # rubikscube-3d in rubikscube is "Dev · 3d"
        label = n == project ? "Dev" : "Dev · " (index(n, project "-") == 1 ? substr(n, length(project) + 2) : n)
        return link("dev", "http://" n ".devvm:8000/", label, n ".devvm")
      }
      NR == FNR { route[$1] = 1; order[++routes] = $1; next }   # stdin: the Caddy names
      /^#/ || !NF { next }
      function panel(name, links) { return sprintf("<DT><H3>%s</H3>\n  <DL><p>\n%s  </DL><p>\n", esc(name), links) }
      {
        links = ""
        n = split($2, devs, ",")
        for (i = 1; i <= n; i++) {
          if (devs[i] == "") continue
          if (!(devs[i] in route)) printf "make-bookmarks.sh: %s.devvm is not in provision/caddy.sh\n", devs[i] > "/dev/stderr"
          claimed[devs[i]] = 1
          links = links dev($1, devs[i])
        }
        web = links != ""
        if ($3 != "") links = links link("live", $3, "Live", host($3))
        if ($4 != "") links = links link("repo", "https://github.com/" $4, "GitHub", $4)
        if (web) printf "%s", panel($1, links); else other = other panel($1, links)
      }
      END {
        for (i = 1; i <= routes; i++) {
          r = order[i]
          if (!(r in claimed)) printf "%s", panel(r, dev(r, r))
        }
        if (other != "") printf "</DL><p>\n<H2>Other projects</H2>\n<DL><p>\n%s", other
      }' - "$projects"
  echo '</DL><p>'
} > "$out"
echo "Wrote $out"
