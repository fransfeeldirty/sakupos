/**
 * SakuPOS Free Issue Relay (Cloudflare Workers)
 *
 * Receives bug reports & feature requests directly from SakuPOS (Android, Windows, Web)
 * and creates GitHub Issues in `harismuda/sakupos` without exposing any GitHub Token
 * inside the open-source app binary.
 *
 * Required Cloudflare Worker Secret (Settings -> Variables and Secrets -> Add -> Secret):
 *   - GITHUB_TOKEN : Fine-Grained PAT with ONLY `Issues: Read and write` on `harismuda/sakupos`
 * Optional Variable:
 *   - GITHUB_REPO  : defaults to `harismuda/sakupos`
 */

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...CORS_HEADERS,
    },
  });
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    if (request.method !== "POST") {
      return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
    }

    if (!env.GITHUB_TOKEN) {
      return jsonResponse(
        { ok: false, error: "Server GITHUB_TOKEN belum dikonfigurasi." },
        500
      );
    }

    let data;
    try {
      data = await request.json();
    } catch {
      return jsonResponse({ ok: false, error: "Payload JSON tidak valid." }, 400);
    }

    const type = data.type === "feature" ? "feature" : "bug";
    const title = String(data.title || "").trim();
    const description = String(data.description || "").trim();
    const contact = String(data.contact || "").trim().slice(0, 120);
    const appVersion = String(data.appVersion || "unknown").trim().slice(0, 30);
    const platform = String(data.platform || "unknown").trim().slice(0, 40);
    const screenSize = String(data.screenSize || "unknown").trim().slice(0, 30);
    const logs = String(data.logs || "").trim().slice(0, 2000);

    if (title.length < 3 || title.length > 120) {
      return jsonResponse(
        { ok: false, error: "Judul laporan harus 3 sampai 120 karakter." },
        400
      );
    }
    if (description.length < 5 || description.length > 3000) {
      return jsonResponse(
        { ok: false, error: "Deskripsi laporan harus 5 sampai 3000 karakter." },
        400
      );
    }

    const prefix = type === "feature" ? "[Feature]" : "[Bug]";
    const label = type === "feature" ? "enhancement" : "bug";
    const issueTitle = `${prefix}: ${title}`;

    const lines = [
      type === "feature" ? "### Usulan Fitur (Dari Aplikasi SakuPOS)" : "### Laporan Bug (Dari Aplikasi SakuPOS)",
      description,
      "",
      "### Info Perangkat",
      `- **Versi SakuPOS:** v${appVersion}`,
      `- **Platform:** ${platform}`,
      `- **Resolusi Layar:** ${screenSize}`,
    ];

    if (contact) {
      const safeReporter = contact.replace(/(\+62|62|0)8[0-9\-\s]{7,13}/g, "[disembunyikan]");
      lines.push(`- **Pelapor:** ${safeReporter}`);
    }

    if (type === "bug" && logs) {
      lines.push("", "### Log Error Lokal Terakhir", "```text", logs, "```");
    }

    const repo = env.GITHUB_REPO || "harismuda/sakupos";
    const ghResp = await fetch(`https://api.github.com/repos/${repo}/issues`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: "application/vnd.github+json",
        "User-Agent": "SakuPOS-Issue-Relay",
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        title: issueTitle,
        body: lines.join("\n"),
        labels: [label],
      }),
    });

    if (!ghResp.ok) {
      const errText = await ghResp.text();
      return jsonResponse(
        {
          ok: false,
          error: `GitHub API error (${ghResp.status})`,
          detail: errText.slice(0, 300),
        },
        502
      );
    }

    const created = await ghResp.json();
    return jsonResponse({
      ok: true,
      issueNumber: created.number,
      issueUrl: created.html_url,
    });
  },
};
