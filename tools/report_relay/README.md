# Anonymous report relay

GitHub's issue API always needs a credential, so the public repo cannot accept an
unauthenticated `POST` directly. This Cloudflare Worker is the small public relay that
holds the credential for you:

```
Orebound client
  POST https://<worker>/
  { title, body, labels, report, screenshot_name, screenshot_base64 }
        |
        v
Cloudflare Worker  (GITHUB_TOKEN stays here)
  - rate-limits by client IP (optional KV)
  - uploads the screenshot to the crash-reports branch
  - creates the GitHub issue
        |
        v
https://github.com/cpyatescy-cmd/orebound/issues/<n>
```

The game server never receives a GitHub token. The relay token needs only:

- **Issues: read and write** — create issues;
- **Contents: read and write** — create the `crash-reports` branch and upload
  screenshots.

## Deploy

```powershell
npm install -g wrangler
cd tools/report_relay
wrangler login
wrangler kv namespace create REPORTS_KV   # put the id in wrangler.toml
wrangler secret put GITHUB_TOKEN
wrangler deploy
```

A newly registered `<account>.workers.dev` subdomain can take several hours to receive
its TLS certificate. Until then HTTPS handshakes fail while plain HTTP already reaches the
Worker; no redeploy is needed once the certificate is issued.

Set `GITHUB_REPO` in `wrangler.toml` if you fork the project. Then point clients at the
Worker:

```powershell
$env:OREBOUND_REPORT_ENDPOINT = "https://orebound-report-relay.<account>.workers.dev"
```

or set `"endpoint"` in `user://orebound_reporting.json`, or change `endpoint` in
`data/reporting.json` before building.

## Rate limiting

Create a KV namespace and uncomment the binding in `wrangler.toml`:

```powershell
wrangler kv namespace create REPORTS_KV
```

Without KV the relay still works, but it cannot rate-limit. Cloudflare's own WAF rate
limits are also a good idea for a public endpoint.

## Payload

The relay accepts the exact payload produced by `Reports._dispatch_webhook()`:

```json
{
  "repository": "cpyatescy-cmd/orebound",
  "title": "[Bug] ...",
  "body": "Markdown issue body",
  "labels": [],
  "report": { "id": "...", "kind": "bug", "context": {}, "session": {} },
  "screenshot_name": "bug_20261206_120000.jpg",
  "screenshot_base64": "...."
}
```

It validates the JSON, caps the body at 8 MB, sanitizes the title, keeps the report body,
uploads a PNG/JPEG/WebP/GIF screenshot if present, adds `anonymous-report` plus `bug`,
`crash` or `feature-request`, and returns:

```json
{ "ok": true, "html_url": "...", "number": 123 }
```

## Safety notes

- Do not put a GitHub token in the game binary, a save file or a public build.
- Keep the relay token fine-grained to this one repository.
- Public issue text is untrusted. The automation treats it as data and only opens
  auto-fix PRs for trusted authors or issues a maintainer labels `autofix`.
- Screenshots are public once uploaded to the `crash-reports` branch. The in-game
  reporting dialog says so.
