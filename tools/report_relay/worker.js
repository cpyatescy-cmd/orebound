/**
 * Orebound anonymous report relay.
 *
 * Clients POST the same JSON payload the in-game reporter sends to
 * OREBOUND_REPORT_ENDPOINT. This Worker holds the GitHub credential, uploads the
 * screenshot to the crash-reports branch, creates the issue, and returns
 * { ok, html_url, number }.
 *
 * Required Worker secrets/vars:
 *   GITHUB_TOKEN  fine-grained token with Issues: RW and Contents: RW
 *   GITHUB_REPO   e.g. cpyatescy-cmd/orebound
 *
 * Optional:
 *   ALLOWED_ORIGIN       CORS origin (default "*")
 *   ISSUE_LABELS         comma-separated labels (default "anonymous-report")
 *   CRASH_BRANCH         screenshot branch (default "crash-reports")
 *   MAX_BODY_BYTES       request cap (default 8_000_000)
 *   REPORTS_KV           KV namespace binding for per-IP rate limiting
 */

const API = "https://api.github.com";
const DEFAULT_BRANCH = "crash-reports";

export default {
  async fetch(request, env) {
    const origin = env.ALLOWED_ORIGIN || "*";
    const cors = {
      "Access-Control-Allow-Origin": origin,
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "content-type",
      "Access-Control-Max-Age": "86400",
    };
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: cors });
    }
    if (request.method !== "POST") {
      return json({ ok: false, error: "POST required" }, 405, cors);
    }
    if (!env.GITHUB_TOKEN || !env.GITHUB_REPO) {
      return json({ ok: false, error: "Relay is not configured" }, 503, cors);
    }

    const maxBytes = Number(env.MAX_BODY_BYTES || 8_000_000);
    const text = await request.text();
    if (text.length > maxBytes) {
      return json({ ok: false, error: "Report is too large" }, 413, cors);
    }

    const clientIp = request.headers.get("cf-connecting-ip") || "unknown";
    const limited = await rateLimited(env, clientIp);
    if (limited) {
      return json({ ok: false, error: "Too many reports; try again later" }, 429, cors);
    }

    let payload;
    try {
      payload = JSON.parse(text);
    } catch {
      return json({ ok: false, error: "Invalid JSON" }, 400, cors);
    }
    if (!payload || typeof payload !== "object") {
      return json({ ok: false, error: "Invalid report" }, 400, cors);
    }

    const requestedKind = String(payload.report?.kind || "").toLowerCase();
    const kind = ["bug", "crash", "feature"].includes(requestedKind)
      ? requestedKind
      : (String(payload.title).startsWith("[Crash]") ? "crash"
        : (String(payload.title).startsWith("[Feature]") ? "feature" : "bug"));
    const title = cleanTitle(payload.title, kind);
    let body = cleanBody(payload.body, kind);
    if (!body) {
      return json({ ok: false, error: "Empty report body" }, 400, cors);
    }

    const repo = String(env.GITHUB_REPO);
    const branch = String(env.CRASH_BRANCH || DEFAULT_BRANCH);

    // A retried upload must not open a second issue for the same report.
    const reportId = String(payload.report?.id || "").trim();
    const dedupeKey = reportId ? `issue:${reportId}` : "";
    if (dedupeKey && env.REPORTS_KV) {
      const existing = await env.REPORTS_KV.get(dedupeKey);
      if (existing) {
        return json({
          ok: true,
          url: existing,
          html_url: existing,
          duplicate: true,
        }, 200, cors);
      }
    }

    let screenshotUrl = "";
    try {
      if (payload.screenshot_base64 && payload.screenshot_name) {
        screenshotUrl = await uploadScreenshot(env, repo, branch, payload);
      }
    } catch (error) {
      // A missing screenshot must never lose the report.
      console.error("screenshot upload failed", error);
    }
    if (screenshotUrl) {
      body += `\n\n### Screenshot\n\n![screenshot](${screenshotUrl})\n`;
    }
    body += "\n\n---\n*Submitted anonymously through the public Orebound report relay.*";

    const labels = String(env.ISSUE_LABELS || "anonymous-report")
      .split(",")
      .map((label) => label.trim())
      .filter(Boolean);
    if (kind === "crash" && !labels.includes("crash")) labels.push("crash");
    if (kind === "bug" && !labels.includes("bug")) labels.push("bug");
    if (kind === "feature" && !labels.includes("feature-request")) labels.push("feature-request");

    const issueResponse = await gh(env, `/repos/${repo}/issues`, {
      method: "POST",
      body: JSON.stringify({ title, body, labels }),
    });
    if (!issueResponse.ok) {
      const detail = await issueResponse.text();
      console.error("issue creation failed", issueResponse.status, detail);
      return json({ ok: false, error: "GitHub issue creation failed" }, 502, cors);
    }
    const issue = await issueResponse.json();
    if (dedupeKey && env.REPORTS_KV && issue.html_url) {
      await env.REPORTS_KV.put(dedupeKey, issue.html_url, { expirationTtl: 604800 });
    }
    return json({
      ok: true,
      html_url: issue.html_url,
      number: issue.number,
      url: issue.html_url,
    }, 200, cors);
  },
};

async function rateLimited(env, ip) {
  if (!env.REPORTS_KV) return false;
  const window = Math.floor(Date.now() / 300000);
  const key = `report:${ip}:${window}`;
  const count = Number((await env.REPORTS_KV.get(key)) || 0);
  if (count >= 12) return true;
  await env.REPORTS_KV.put(key, String(count + 1), { expirationTtl: 600 });
  return false;
}

async function uploadScreenshot(env, repo, branch, payload) {
  const name = safeName(payload.screenshot_name);
  if (!name) return "";
  const base64 = String(payload.screenshot_base64);
  if (base64.length > 6_000_000) return "";
  await ensureBranch(env, repo, branch);
  const response = await gh(env, `/repos/${repo}/contents/${name}`, {
    method: "PUT",
    body: JSON.stringify({
      message: `Add anonymous report screenshot ${name}`,
      content: base64,
      branch,
    }),
  });
  if (!response.ok) {
    console.error("screenshot PUT failed", response.status, await response.text());
    return "";
  }
  const data = await response.json();
  return data.content?.download_url
    || `https://raw.githubusercontent.com/${repo}/${branch}/${name}`;
}

async function ensureBranch(env, repo, branch) {
  const existing = await gh(env, `/repos/${repo}/git/ref/heads/${branch}`);
  if (existing.ok) return true;
  const main = await gh(env, `/repos/${repo}/git/ref/heads/main`);
  if (!main.ok) return false;
  const data = await main.json();
  const sha = data.object?.sha;
  if (!sha) return false;
  const created = await gh(env, `/repos/${repo}/git/refs`, {
    method: "POST",
    body: JSON.stringify({ ref: `refs/heads/${branch}`, sha }),
  });
  return created.ok || created.status === 422;
}

function gh(env, path, options = {}) {
  return fetch(`${API}${path}`, {
    ...options,
    headers: {
      Accept: "application/vnd.github+json",
      Authorization: `Bearer ${env.GITHUB_TOKEN}`,
      "X-GitHub-Api-Version": "2022-11-28",
      "User-Agent": "Orebound-Report-Relay",
      "Content-Type": "application/json",
      ...(options.headers || {}),
    },
  });
}

function cleanTitle(value, kind) {
  const fallback = kind === "crash" ? "[Crash] Anonymous report"
    : (kind === "feature" ? "[Feature] Anonymous request" : "[Bug] Anonymous report");
  const title = String(value || fallback)
    .replace(/[\u0000-\u001f\u007f]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  if (!title) return fallback;
  return title.length > 160 ? `${title.slice(0, 157)}...` : title;
}

function cleanBody(value, kind) {
  if (typeof value !== "string") return "";
  const trimmed = value.replace(/\u0000/g, "").trim();
  if (!trimmed) return "";
  const header = kind === "crash"
    ? "## Anonymous crash report\n\n"
    : (kind === "feature" ? "## Anonymous feature request\n\n" : "## Anonymous bug report\n\n");
  return header + trimmed.slice(0, 60000);
}

function safeName(value) {
  const raw = String(value || "").replace(/[^A-Za-z0-9._-]/g, "_");
  if (!/\.(png|jpe?g|webp|gif)$/i.test(raw)) return "";
  return raw.slice(-120);
}

function json(data, status, headers) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...headers, "Content-Type": "application/json; charset=utf-8" },
  });
}
