# GitHub automation

Orebound is a public repository. Three automations operate on issues and one builds a
nightly prerelease.

## Public anonymous reporting

GitHub requires a credential to create an issue, so clients do not talk to GitHub
directly. The game sends reports to the **report relay** in
[`tools/report_relay`](../tools/report_relay/README.md). The relay holds a fine-grained
GitHub token, uploads the screenshot to the `crash-reports` branch, creates the issue and
returns its URL.

Point clients at the relay with:

```powershell
$env:OREBOUND_REPORT_ENDPOINT = "https://orebound-report-relay.<account>.workers.dev"
```

or with `endpoint` in `data/reporting.json`. Without a relay, the in-game reporter still
works for developers with an authenticated `gh` CLI or `OREBOUND_GITHUB_TOKEN`, and falls
back to a local queue plus a prefilled issue URL.

## Issue triage

`.github/workflows/issue-triage.yml` runs on new, reopened or edited issues:

- crash reports get `crash`; other reports get `bug`;
- every bug/crash gets `needs-triage` and `auto-triaged`;
- a linked `[Feature]` issue is created with `feature-request`, because a reported bug
  is treated as evidence of a missing capability or guard rail;
- `docs/FEATURE_REQUESTS.md` is refreshed and committed;
- the original issue gets an automated triage comment with the feature link.

The script is idempotent: `auto-triaged` issues are skipped on later edits.

## Feature request list

`.github/workflows/feature-list.yml` regenerates
[`docs/FEATURE_REQUESTS.md`](FEATURE_REQUESTS.md) from open `feature-request` issues. It
runs on issue changes and nightly, commits only when the list changed, and includes the
source bug for derived requests.

## Automated fixes

`.github/workflows/autofix.yml` opens a fix PR when:

- a maintainer adds the `autofix` label, or
- `AUTOFIX_ENABLED=true` and the issue author is `OWNER`, `MEMBER` or `COLLABORATOR`.

Public anonymous reports are **not** auto-patched by default. The relay adds the
`anonymous-report` label, and the workflow ignores that label for automatic runs even if
`AUTOFIX_ENABLED=true`. This prevents untrusted issue text from steering code changes. A
maintainer can add `autofix` after reviewing a report.

The fixer:

1. selects relevant source/data/docs files from the report keywords;
2. calls an OpenAI-compatible chat-completions endpoint;
3. requires a unified diff limited to `scripts/`, `data/`, `docs/`, `README.md`,
   `project.godot` or `export_presets.cfg`;
4. applies the diff, copies the tree to a clean sandbox without `.git`, then runs
   `godot --headless --path . -- --selftest` with tokens and autofix secrets removed
   from the environment;
5. on success pushes `autofix/issue-<n>-<timestamp>`, opens a PR, comments and closes
   the issue;
6. on failure reverts the patch and leaves the issue open with the test tail.

Configure it with repository secrets/variables:

| Name | Kind | Purpose |
| --- | --- | --- |
| `AUTOFIX_API_KEY` | secret | API key for the chat-completions provider |
| `AUTOFIX_ENABLED` | variable | `true` lets trusted authors trigger auto-fix automatically; otherwise use the `autofix` label |
| `AUTOFIX_API_BASE` | variable | Base URL, default `https://api.openai.com/v1` |
| `AUTOFIX_MODEL` | variable | Model ID, default `gpt-4.1` |
| `AUTOFIX_CLOSE_ISSUE` | variable | `true` to close after a passing fix, default `true` |

If `AUTOFIX_API_KEY` is missing, the workflow comments that a maintainer must review the
report instead of failing the issue.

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

## CI

`.github/workflows/ci.yml` runs on every push and pull request:

- compiles the Python automation scripts;
- installs Godot headless;
- runs the full 722-check suite.

## Repository settings

- **Visibility:** public.
- **Issues:** enabled; templates in `.github/ISSUE_TEMPLATE/`.
- **Actions:** enabled with read/write workflow permissions.
- **Labels:** `crash`, `anonymous-report`, `auto-triaged`, `feature-request`,
  `needs-triage`, `autofix`, `autofix-pr` are ensured by the triage workflow (and were
  created for this repository during setup). `nightly` marks the scheduled release
  workflow.
- **Secrets/variables:** add only the ones above that you actually use. No token is
  stored in the game or in the repository.

## Safety notes

- Issue bodies and screenshots are public. The report dialog and docs warn about this.
- The relay token is fine-grained to this repository; keep it in the Worker secret store.
- The autofix workflow never touches `.github/`, `tools/`, `builds/` or key material.
- The autofix workflow reverts any patch that fails the suite.
- Nightly releases are prereleases tagged `nightly-*`; they do not replace stable
  releases.
