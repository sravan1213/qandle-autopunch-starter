# qandle-autopunch starter (retired)

> **This template is retired and archived.** Use the one-line Cloudflare setup in
> [qandle-autopunch](https://github.com/sravan1213/qandle-autopunch#set-up-about-5-minutes) instead:
> GitHub didn't run this template's schedule in free private repos.

A template for your own **private** repo that clocks you in and out of Qandle using the [qandle-autopunch](https://github.com/sravan1213/qandle-autopunch) action. Your password stays in your repo's encrypted secrets; nobody else can see it.

Check first that automated attendance punching is allowed where you work. Every punch is recorded under your name.

> **Free GitHub account? Use the [Cloudflare setup](https://github.com/sravan1213/qandle-autopunch#set-up-about-5-minutes) instead.**
> On a free personal account, GitHub did not run this template's scheduled workflow in a private repo
> (manual runs worked), so nothing punched. A public repo isn't an option either: its logs would show
> your punch times. The Cloudflare Worker runs the same code on a free schedule that works.

## Set up
You need the [GitHub CLI](https://cli.github.com), logged in (`gh auth login`). Download the script:

```bash
curl -fsSL https://raw.githubusercontent.com/sravan1213/qandle-autopunch-starter/main/setup.sh -o setup.sh
```

Read it before running it, then:

```bash
bash setup.sh
```

The script creates your private repo from this template, asks for your Qandle address, email and password (hidden), and runs a read-only status check. It only starts punching if you say yes.

Don't fork this repo, and don't make your copy public. Forks start with schedules turned off, and Actions logs in a public repo show your punch times.

## What it does
- **Clock-in:** a random moment between 08:50 and 09:00 IST on weekdays. Set the repo variable `AUTO_IN=false` to clock in yourself.
- **Clock-out:** `OUT_AFTER` (default `9:10`) after your actual clock-in, plus a random 0–10 minutes. Checks run every 20 minutes, 17:00–22:40 IST.
- **Skips:** weekends, Qandle holidays, approved leave, and dates in `skip-dates.txt`.
- **No double punches:** it reads Qandle first, so a repeated run does nothing.

## Settings
Change them in your repo under Settings → Secrets and variables → Actions:

| Name | Kind | Meaning |
| --- | --- | --- |
| `QANDLE_EMAIL`, `QANDLE_PASSWORD` | Secret | Your Qandle login. |
| `QANDLE_BASE_URL` | Variable | `https://<company>.qandle.com` |
| `PAUSED` | Variable | `true` stops all scheduled punching. |
| `AUTO_IN` / `AUTO_OUT` | Variable | `false` turns off that punch. |
| `IN_WINDOW` | Variable | Clock-in window, for example `09:20-09:30`. If you change it, move the clock-in crons in `punch.yml` to about 15 minutes before the window. |
| `OUT_AFTER` | Variable | Time after clock-in to clock out, for example `8:30`. |
| `OUT_RANDOM_MIN` | Variable | Random extra minutes, 0–60. Default 10. |

**Manual runs:** go to Actions → **Qandle punch** → Run workflow.
- `status` is read-only.
- `in` / `out` with dry run unticked punches right away.

## Updates
`punch.yml` pins the action to a full commit, because that step receives your password. Dependabot opens a pull request when there's a new version. Read the release notes, then merge.
