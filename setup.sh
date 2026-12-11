#!/usr/bin/env bash
# Sets up Qandle autopunch for you in about 2 minutes:
#   1. creates YOUR OWN private repo from this template (with the GitHub CLI, gh)
#   2. stores your Qandle address, email and password in that repo's encrypted settings
#   3. runs a read-only status check
#   4. asks whether to start scheduled punching
#
# Your password is read without echo and piped straight into `gh secret set`. It is never written
# to disk, put on a command line, or sent anywhere except GitHub's secret store for your repo.
#
#   bash setup.sh
set -euo pipefail

TEMPLATE="sravan1213/qandle-autopunch-starter"

say()  { printf '\n\033[1m%s\033[0m\n' "$*"; }
fail() { printf '\nError: %s\n' "$*" >&2; exit 1; }
ask()  { local prompt=$1 default=${2:-} reply; read -r -p "$prompt${default:+ [$default]}: " reply; printf '%s' "${reply:-$default}"; }
yes_no() { local reply; read -r -p "$1 [y/N]: " reply; [[ $reply =~ ^[Yy] ]]; }

command -v gh >/dev/null || fail "Install the GitHub CLI first: https://cli.github.com"
gh auth status >/dev/null 2>&1 || fail "Log in first: gh auth login"
OWNER=$(gh api user -q .login)

say "Qandle autopunch setup for GitHub user $OWNER"
echo "Note: on free GitHub accounts, scheduled workflows did not run in private repos. If nothing punches,"
echo "use the Cloudflare setup instead: https://github.com/sravan1213/qandle-autopunch#set-up-about-5-minutes"
echo "Check first that automated attendance punching is allowed where you work."
echo "Your Qandle login must be email + password (no OTP or single sign-on)."

# --- 1. Your private repo --------------------------------------------------------------------
NAME=$(ask "Name for your new private repo" "my-qandle")
[[ $NAME =~ ^[A-Za-z0-9._-]+$ ]] || fail "Use letters, digits, . _ or - in the repo name."
REPO="$OWNER/$NAME"
if gh repo view "$REPO" >/dev/null 2>&1; then
  fail "$REPO already exists. Pick another name, or delete it first."
fi

# --- 2. Your details -------------------------------------------------------------------------
URL=$(ask "Your Qandle address, e.g. https://yourcompany.qandle.com")
URL=${URL%/}
[[ $URL =~ ^https://[A-Za-z0-9.-]+$ ]] || fail "The address should look like https://yourcompany.qandle.com"

EMAIL=$(ask "Qandle login email")
[[ -n $EMAIL ]] || fail "Email is required."
read -r -s -p "Qandle password (typing is hidden): " PASSWORD; echo
[[ -n $PASSWORD ]] || fail "Password is required."

echo
echo "Clock-in: a random moment between 08:50 and 09:00 IST on weekdays."
AUTO_IN=true
yes_no "Clock in automatically? (No = you clock in yourself)" || AUTO_IN=false
OUT_AFTER=$(ask "Clock out how long after you clock in? (H:MM, plus a random 0-10 min)" "9:10")
[[ $OUT_AFTER =~ ^[0-9]{1,2}:[0-5][0-9]$ ]] || fail "Use hours:minutes, like 9:10"

# --- 3. Create and configure ----------------------------------------------------------------
say "Creating private repo $REPO from $TEMPLATE"
gh repo create "$REPO" --private --template "$TEMPLATE" --description "My Qandle autopunch (private)" >/dev/null

gh variable set PAUSED --repo "$REPO" --body "true"   # nothing punches until you say so below
gh variable set QANDLE_BASE_URL --repo "$REPO" --body "$URL"
gh variable set AUTO_IN --repo "$REPO" --body "$AUTO_IN"
gh variable set OUT_AFTER --repo "$REPO" --body "$OUT_AFTER"
printf '%s' "$EMAIL" | gh secret set QANDLE_EMAIL --repo "$REPO"
printf '%s' "$PASSWORD" | gh secret set QANDLE_PASSWORD --repo "$REPO"
unset PASSWORD
echo "Saved. Secrets are encrypted by GitHub; nobody can read them back, you included."

# --- 4. Read-only status check --------------------------------------------------------------
say "Running a read-only status check (no punch)"
for i in $(seq 1 20); do
  gh workflow run punch.yml --repo "$REPO" -f action=status -f dry_run=true >/dev/null 2>&1 && break
  [[ $i == 20 ]] && fail "Couldn't start the check. Open https://github.com/$REPO/actions and run 'Qandle punch' with 'status'."
  sleep 3   # a new repo takes a few seconds to register its workflows
done
sleep 5
RUN=""
for i in $(seq 1 20); do
  RUN=$(gh run list --repo "$REPO" --workflow punch.yml --event workflow_dispatch --limit 1 --json databaseId -q '.[0].databaseId')
  [[ -n $RUN ]] && break
  sleep 3
done
[[ -n $RUN ]] || fail "Couldn't find the check run. Look at https://github.com/$REPO/actions"
gh run watch "$RUN" --repo "$REPO" --interval 5 >/dev/null 2>&1 || true
CONCLUSION=$(gh run view "$RUN" --repo "$REPO" --json conclusion -q .conclusion)
gh run view "$RUN" --repo "$REPO" --log 2>/dev/null \
  | grep -E 'Status |Qandle calendar|Approved leave|Scheduled clock|Clocked in|Failed' \
  | sed -E 's/^.*Z \[[^]]*\] /  /' || true

if [[ $CONCLUSION != success ]]; then
  echo
  echo "The check failed. Usually the address, email or password is wrong."
  echo "Fix them at https://github.com/$REPO/settings/secrets/actions and run the check again from the Actions tab."
  echo "Scheduled punching stays paused (repo variable PAUSED=true)."
  exit 1
fi

# --- 5. Start --------------------------------------------------------------------------------
echo
if yes_no "Start scheduled punching now?"; then
  gh variable set PAUSED --repo "$REPO" --body "false"
  echo "On. It punches on weekdays and skips holidays, approved leave and dates in skip-dates.txt."
else
  echo "Left paused. To start later: gh variable set PAUSED --repo $REPO --body false"
fi

say "Done: https://github.com/$REPO"
cat <<EOF
- Get an email if a run fails: https://github.com/settings/notifications -> Actions -> "Only notify for failed workflows".
- Days off: add YYYY-MM-DD lines to skip-dates.txt in your repo (you can edit it on github.com).
- Stop everything: gh variable set PAUSED --repo $REPO --body true
- Updates arrive as Dependabot pull requests in your repo. Read the release notes before merging.
EOF
