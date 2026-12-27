#!/usr/bin/env bash
# Host-side. Creates the VM and wires it to the Claude Code and Antigravity desktop apps.
# Idempotent: safe to re-run.
set -euo pipefail

VM_NAME="${VM_NAME:-dev}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Not the 60GiB sparse ceiling — the realistic peak is ~20GB (see dev.yaml's
# budget), so this is that plus headroom. It was 60 when the ceiling was
# 120GiB, which would have refused to run even after Docker Desktop's 31GB
# came back: 20GB free + 31GB = 51GB.
DISK_NEEDED_GB=35

say() { printf '\n==> %s\n' "$*"; }

# --- 1. Disk ------------------------------------------------------------------
# The VM disk is sparse, but it still needs somewhere to grow. On this machine
# the space comes from Docker Desktop (~47GB) — quit it and delete its data
# BEFORE creating the VM, not after.
# Only gates creating the VM: restarting an existing one (update-vm.sh) does
# not need the headroom up front, and refusing there leaves the VM stopped.
vm_exists=false
command -v limactl >/dev/null && grep -qx "$VM_NAME" < <(limactl list --quiet 2>/dev/null) && vm_exists=true
avail_gb=$(df -g / | awk 'NR==2 {print $4}')
say "Free disk: ${avail_gb}GB (want >= ${DISK_NEEDED_GB}GB to create the VM)"
if [ "$vm_exists" = false ] && [ "$avail_gb" -lt "$DISK_NEEDED_GB" ]; then
  cat >&2 <<MSG
Not enough free disk.

  Docker Desktop's data is the likely culprit — its Docker.raw is ~31GB
  on disk. Check what you would lose before deleting it:
    docker system df            # images / volumes / build cache
    docker volume ls            # named volumes hold DATA, not just images

  Quit Docker Desktop, then delete that directory, then re-run this script.
  Do NOT delete it while the VM migration is unverified if you still have
  containers you care about.
MSG
  exit 1
fi

# --- 2. Lima ------------------------------------------------------------------
# Homebrew is the one host prerequisite (see README "Quickstart"). Not installed
# from here: its installer is interactive and asks for sudo, so it is the
# user's call to run it.
if ! command -v limactl >/dev/null && ! command -v brew >/dev/null; then
  cat >&2 <<'MSG'
Homebrew is not installed (or not on PATH). It is needed to install Lima.

  Install it from https://brew.sh, which gives the current one-line command.

  When the installer finishes, it prints two or three "Next steps" commands
  that add brew to your PATH. Run those, open a new terminal, check with
    brew --version
  and then re-run ./bootstrap.sh.
MSG
  exit 1
fi
command -v limactl >/dev/null || { say "Installing Lima"; brew install lima; }

if grep -qx "$VM_NAME" < <(limactl list --quiet 2>/dev/null); then
  say "VM '$VM_NAME' exists — starting if stopped"
  limactl start "$VM_NAME"
else
  say "Creating VM '$VM_NAME' (first run pulls the Ubuntu image; several minutes)"
  limactl start "$HERE/dev.yaml" --name="$VM_NAME" --tty=false
fi

# --- 3. SSH config ------------------------------------------------------------
# This is the integration point: it writes a real `lima-dev` Host block, which
# is exactly what the desktop app's SSH connection dialog consumes.
say "Updating ~/.ssh/config"
touch ~/.ssh/config
tmp="$(mktemp)"
# Drop any previous lima-<name> block, then append a fresh one.
awk -v host="lima-${VM_NAME}" '
  $1=="Host" { skip = ($2==host) }
  !skip
' ~/.ssh/config > "$tmp"
limactl show-ssh "$VM_NAME" --format=config >> "$tmp"
# Never let a regenerated block silently enable agent forwarding: the VM has
# its own GitHub key on purpose (see setup-github.sh).
if grep -qi '^[[:space:]]*ForwardAgent[[:space:]]\+yes' "$tmp"; then
  say "WARNING: ForwardAgent yes appeared in ~/.ssh/config — removing"
  sed -i '' '/^[[:space:]]*ForwardAgent[[:space:]]*yes/d' "$tmp"
fi
install -m 600 "$tmp" ~/.ssh/config && rm -f "$tmp"

# --- 4. Service names ---------------------------------------------------------
# Caddy in the VM routes http://<name>.devvm to a VM port; the Mac must resolve
# each name to 127.0.0.1. Names come from the Caddyfile in provision/caddy.sh. Only asks for
# sudo when a name is missing.
missing=""
while read -r name; do
  awk -v n="$name" '$1=="127.0.0.1" { for (i=2; i<=NF; i++) if ($i==n) f=1 } END { exit !f }' /etc/hosts \
    || missing="$missing $name"
done < <(grep -oE 'http://[a-z0-9-]+\.devvm' "$HERE/provision/caddy.sh" | sed 's|http://||' | sort -u)
if [ -n "$missing" ]; then
  say "Adding to /etc/hosts (sudo):$missing"
  echo "127.0.0.1$missing" | sudo tee -a /etc/hosts > /dev/null \
    || say "  (skipped — add this line to /etc/hosts by hand: 127.0.0.1$missing)"
fi

# --- 5. Time Machine ----------------------------------------------------------
# A 120GB disk image that changes constantly will otherwise be re-backed-up
# forever. Nothing in the VM is backed up as a result — which is fine, because
# everything that matters is in git and pushed. That is a real obligation, not
# a shrug: push before you stop for the day.
if ! grep -q '\[Excluded\]' < <(tmutil isexcluded ~/.lima 2>/dev/null); then
  say "Excluding ~/.lima from Time Machine"
  tmutil addexclusion ~/.lima || say "  (skipped — needs Full Disk Access)"
fi

say "Done."
cat <<MSG

  Next:
    1. Claude Code desktop app -> environment dropdown -> + Add SSH connection
         Name:          dev vm
         SSH Host:      lima-${VM_NAME}
         Port / Key:    leave empty (taken from ~/.ssh/config)
       It installs Claude Code on the VM itself on first connect.

       Antigravity App works the same way via ~/.ssh/config:
         sidebar SSH option, project menu -> SSH Host..., or
         Command Palette -> Connect to SSH Host... -> lima-${VM_NAME}
       It sets up its remote server on the VM on first connect.

    2. Inside the VM, once:
         limactl shell ${VM_NAME}
         bash /tmp/setup-github.sh     # copy it over first, see README

    3. WebStorm, on the host:
         brew install --cask jetbrains-gateway
         Gateway -> SSH -> lima-${VM_NAME} -> pick a dir under ~/projects/current
       Gateway installs the backend into the VM itself on first connect. The
       thin client is the only JetBrains process on the Mac.

    4. Sanity check:
         limactl shell ${VM_NAME} -- bash -lc 'node -v; pnpm -v; openspec --version; java -version; docker run --rm hello-world'
MSG
