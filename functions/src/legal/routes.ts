import type { Hono } from "hono";
import type { AuthVariables } from "../lib/auth.js";
import { LEGAL_PAGES, LEGAL_VERSION, type LegalLang, type LegalPage, legalTexts } from "./content.js";

/** `GET /legal/:page?lang=fr|en` : pages légales publiques. Aucune base, aucun cookie. */
export function registerLegalRoutes(app: Hono<{ Variables: AuthVariables }>) {
  app.get("/legal/:page", (c) => {
    const page = LEGAL_PAGES.find((p) => p === c.req.param("page"));
    if (!page) return c.redirect("/legal/terms");
    const asked = c.req.query("lang") ?? c.req.header("accept-language") ?? "";
    const lang: LegalLang = asked.toLowerCase().startsWith("en") ? "en" : "fr";
    c.header("Cache-Control", "public, max-age=3600");
    c.header("Vary", "Accept-Language");
    return c.html(render(page, lang));
  });
}

function render(page: LegalPage, lang: LegalLang): string {
  const text = legalTexts[lang][page];
  const date = new Intl.DateTimeFormat(lang, { dateStyle: "long", timeZone: "UTC" }).format(new Date(LEGAL_VERSION));
  const nav = LEGAL_PAGES.map(
    (p) =>
      `<a href="/legal/${p}?lang=${lang}"${p === page ? ' aria-current="page"' : ""}>${legalTexts[lang][p].title}</a>`,
  ).join("");
  const langs = (["fr", "en"] as const)
    .map((l) => `<a href="/legal/${page}?lang=${l}" lang="${l}"${l === lang ? ' aria-current="true"' : ""}>${l.toUpperCase()}</a>`)
    .join("");
  return `<!doctype html><html lang="${lang}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${text.title} · DYM</title>
<style>
*{box-sizing:border-box}body{margin:0;font:17px/1.6 system-ui,sans-serif;background:#fff;color:#1b1f1c}
.w{max-width:680px;margin:0 auto;padding:0 20px}
header .w{display:flex;justify-content:space-between;align-items:center;min-height:64px}
header strong{color:#0e4632;font-size:22px;letter-spacing:.02em}
a{color:#0e4632;text-underline-offset:3px}
nav a{display:inline-flex;align-items:center;min-height:48px;margin-right:20px;color:#5b625d;text-decoration:none}
.l a{margin:0 0 0 16px}
nav a[aria-current]{color:#0e4632;font-weight:600;text-decoration:underline}
h1{font-size:32px;line-height:1.2;margin:32px 0 8px;text-wrap:balance}h2{font-size:19px;margin:32px 0 6px}
p{margin:0 0 12px}ul{margin:0 0 12px;padding-left:20px}li{margin:6px 0}
.d{color:#5b625d;font-size:15px}footer{border-top:1px solid #e6e8e6;margin-top:48px;padding:12px 0 32px}
</style></head><body>
<header><div class="w"><strong>DYM</strong><nav class="l" aria-label="${lang === "fr" ? "Langue" : "Language"}">${langs}</nav></div></header>
<main class="w"><h1>${text.title}</h1><p>${text.lead}</p>
<p class="d">${lang === "fr" ? "Mise à jour le" : "Updated on"} ${date}</p>
${text.sections.map((s) => `<h2>${s.title}</h2>${s.html}`).join("\n")}
</main><footer><nav class="w" aria-label="${lang === "fr" ? "Pages légales" : "Legal pages"}">${nav}</nav></footer>
</body></html>`;
}
