# GitHub automation

Orebound is a public repository. Three automations operate on issues and one builds a
nightly prerelease.

## Public anonymous reporting

GitHub requires a credential to create an issue, so clients do not talk to GitHub
directly. The game sends reports to the **report relay** in
[`tools/report_relay`](../tools/report_relay/README.md). The relay holds a fine-grained
GitHub token, uploads the screenshot to the `crash-reports` branch, creates the issue and
returns its URL.

The relay for this repository is deployed at
`https://orebound-report-relay.orebound.workers.dev`, and `data/reporting.json` points at
it. It uses the `REPORTS_KV` namespace for per-IP rate limiting (12 reports per 5 minutes).

Point other clients at the relay with:

```powershell
$env:OREBOUND_REPORT_ENDPOINT = "https://orebound-report-relay.orebound.workers.dev"
```

or with `endpoint` in `data/reporting.json`. Without a relay, the in-game reporter still
works for developers with an authenticated `gh` CLI or `OREBOUND_GITHUB_TOKEN`, and falls
back to a local queue plus a prefilled issue URL.

## Issue triage

`.github/workflows/issue-triage.yml` runs on new, reopened, edited or labelled issues:

- crash reports get `crash`; other reports get `bug`;
- non-feature reports get `needs-triage`, `auto-triaged` and `autofix`, so the fixer is
  queued immediately;
- a bug stays a bug: no feature request is created automatically;
- explicit feature requests get `feature-request` and `auto-triaged`, receive a triage
  comment and are closed because the tracker is the backlog;
- the workflow uses a per-issue concurrency group so simultaneous reports cannot cancel
  each other's triage.

## Feature request tracker

`.github/workflows/feature-list.yml` regenerates
[`docs/FEATURE_REQUESTS.md`](FEATURE_REQUESTS.md) from **all** `feature-request` issues,
including closed ones, with `Open`, `Tracked`, `Implemented` or `Closed` status.

The scheduled sweep also verifies open feature requests:

- it asks the configured model whether the capability already exists;
- if implemented, it comments with evidence, labels `already-implemented`, and closes;
- if not implemented, it labels `tracked`, comments, and closes, leaving the tracker as
  the durable backlog;
- if verification is unavailable, it labels `needs-review` and leaves the request open.

## Scheduled sweep

`.github/workflows/sweep.yml` runs every **15 minutes**:

1. processes up to five open feature requests;
2. refreshes and commits `docs/FEATURE_REQUESTS.md`;
3. picks the oldest open bug and attempts a fix;
4. on success, commits the passing patch to `main`, comments and closes the issue;
5. on failure, labels `needs-manual`, comments with the test tail and leaves the issue
   open.

The sweep uses a credential-free test sandbox and never commits a patch that fails the
headless suite.

## Manual autofix

`.github/workflows/autofix.yml` opens a fix PR when:

- triage labels a non-feature report `autofix` (the default for bugs and crashes), or
- a maintainer adds the `autofix` label, or
- `AUTOFIX_ENABLED=true` and the issue author is `OWNER`, `MEMBER` or `COLLABORATOR`.

Anonymous reports are labelled `autofix` like any other non-feature report, so the fixer
opens a reviewable PR. The scheduled sweep remains the fallback for reports that the fixer
cannot patch. A maintainer can remove and re-add `autofix` to retry a specific issue.

The fixer:

1. selects relevant source/data/docs files from the report keywords;
2. calls an OpenAI-compatible chat-completions endpoint;
3. requires a unified diff limited to `scripts/`, `data/`, `docs/`, `README.md`,
   `project.godot` or `export_presets.cfg`;
4. applies the diff, copies the tree to a clean sandbox without `.git`, then runs
   `godot --headless --path . -- --selftest` with tokens and autofix secrets removed
   from the environment;
5. on success commits to `main` (sweep) or pushes `autofix/issue-<n>-<timestamp>` and
   opens a PR (manual workflow), then comments and closes the issue;
6. on failure reverts the patch, labels `needs-manual` and leaves the issue open.

Configure it with a provider:

| Name | Kind | Purpose |
| --- | --- | --- |
| `AUTOFIX_PROVIDER` | variable | `copilot` (default) uses the GitHub Copilot CLI with `copilot-requests: write`; `api` uses an OpenAI-compatible endpoint |
| `AUTOFIX_API_KEY` | secret | API key when `AUTOFIX_PROVIDER=api` |
| `AUTOFIX_ENABLED` | variable | `true` lets trusted authors trigger the PR workflow automatically; otherwise use the `autofix` label |
| `AUTOFIX_API_BASE` | variable | Base URL for `api`, default `https://api.openai.com/v1` |
| `AUTOFIX_MODEL` | variable | Model ID for `api`, default `gpt-4o-mini` |
| `AUTOFIX_CLOSE_ISSUE` | variable | `true` to close after a passing fix, default `true` |

The default Copilot provider installs `@github/copilot` on the runner and runs it with
`GITHUB_TOKEN` and the `copilot-requests: write` permission. No personal API key is
stored. The repository/account must allow Copilot CLI; if the policy denies it, the
sweep labels the issue `needs-manual` and leaves it open.

GitHub Models was retired in July 2026, so it is not a fallback. For an external
provider, set `AUTOFIX_PROVIDER=api` and add `AUTOFIX_API_KEY`.

## Nightly release

`.github/workflows/nightly.yml` runs daily at 03:00 UTC and on manual dispatch:

1. installs Godot 4.7.2 and export templates on Ubuntu/macOS;
2. runs the full headless suite and stops if any check fails;
3. exports Windows, Linux and Android on Ubuntu;
4. exports an unsigned iOS Xcode project on macOS;
5. creates a `nightly-YYYYMMDD-HHMM` prerelease with a SHA-256 manifest.

Android uses the release keystore when these secrets are present, otherwise it falls back
to a debug-signed APK:

| Name | Kind | Purpose |
| --- | --- | --- |
| `ANDROID_KEYSTORE_BASE64` | secret | base64 of `orebound-release.keystore` |
| `ANDROID_KEYSTORE_PASSWORD` | secret | store/key password |
| `ANDROID_KEYSTORE_USER` | variable | key alias, default `orebound` |

The iOS asset is intentionally an Xcode project because `.ipa` packaging needs a Mac with
signing credentials.

## Daily feature email

`.github/workflows/feature-email.yml` runs daily at 07:00 UTC. It delivers
`docs/FEATURE_REQUESTS.md`. If a bug report reads like a feature change, triage
reclassifies it as `feature-request`, removes `bug`/`crash`, closes the issue, and the
tracker/email keep it visible.

Two transports are supported:

1. **SMTP email** when the secrets below are configured.
2. **GitHub digest issue** otherwise. The job creates or updates a single
   `Orebound daily feature digest` issue labelled `feature-digest`, assigns it to the
   repository owner, and posts one dated comment per day. GitHub emails that
   notification with no extra credentials.

Configure these repository secrets to switch to SMTP:

| Secret | Purpose |
| --- | --- |
| `SMTP_HOST` | SMTP server |
| `SMTP_PORT` | Port, usually `587` |
| `SMTP_USER` | SMTP login |
| `SMTP_PASSWORD` | SMTP password or app password |
| `FEATURE_EMAIL_FROM` | From address |
| `FEATURE_EMAIL_TO` | One or more recipients, comma separated |

Without these secrets the digest issue is used instead.

## Weekly release

`.github/workflows/weekly-release.yml` runs Mondays at 04:00 UTC and on manual dispatch:

1. runs `scripts/ci/bump_version.py` to increment the alpha number (or applies an exact
   `version` input such as `0.4alpha`);
2. updates `project.godot`, `Game.VERSION`, the selftest version check,
   `export_presets.cfg`, `README.md`, `docs/MOBILE.md` and `docs/CHANGELOG.md`;
3. commits and pushes the bump to `main`;
4. calls the reusable release build with the new tag and asset prefix;
5. publishes the versioned Windows, Linux, Android and iOS assets. A dispatch can set
   `make_latest` and clear the prerelease flag to publish it as the repository's latest
   release.

The nightly workflow remains daily; the weekly workflow is the versioned release.

## CI

`.github/workflows/ci.yml` runs on every push and pull request:

- compiles the Python automation scripts;
- installs Godot headless;
- runs the full 842-check suite.

## Release download counts

`.github/workflows/release-downloads.yml` runs every six hours and on manual dispatch. It
reads `download_count` for every asset on every release and rewrites
[`docs/RELEASE_DOWNLOADS.md`](RELEASE_DOWNLOADS.md), committing the table when counts change.
This is the durable per-file download counter for installers, APKs and archives.

## Repository settings

- **Visibility:** public.
- **Issues:** enabled; templates in `.github/ISSUE_TEMPLATE/`.
- **Actions:** enabled with read/write workflow permissions.
- **Labels:** `crash`, `anonymous-report`, `auto-triaged`, `feature-request`,
  `needs-triage`, `needs-manual`, `needs-review`, `tracked`, `already-implemented`,
  `autofix`, `autofix-pr` are ensured by the automation. `nightly` marks the scheduled
  release workflow.
- **Secrets/variables:** add only the ones above that you actually use. No token is
  stored in the game or in the repository.

## Safety notes

- Issue bodies and screenshots are public. The report dialog and docs warn about this.
- The relay token is fine-grained to this repository; keep it in the Worker secret store.
- The autofix workflow never touches `.github/`, `tools/`, `builds/` or key material.
- The autofix workflow reverts any patch that fails the suite.
- Nightly releases are prereleases tagged `nightly-*`; they do not replace stable
  releases.
