import { describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import { LEGAL_PAGES, legalTexts } from "../src/legal/content.js";

const app = createApp({ verifyToken: async (id) => ({ id, claims: {} }) });

describe("pages légales", () => {
  it.each(LEGAL_PAGES.flatMap((p) => [[p, "fr"], [p, "en"]] as const))("%s en %s, sans session", async (page, lang) => {
    const res = await app.request(`http://fn.test/legal/${page}?lang=${lang}`);
    expect(res.status).toBe(200);
    expect(res.headers.get("set-cookie")).toBeNull();
    const html = await res.text();
    expect(html).toContain(`<html lang="${lang}">`);
    expect(html).toContain(legalTexts[lang][page].title);
    expect(html).toContain("contact@kete.digital");
  });

  it("langue du navigateur, français par défaut", async () => {
    const en = await app.request("http://fn.test/legal/terms", { headers: { "Accept-Language": "en-GB,en" } });
    expect(await en.text()).toContain("Terms of use");
    expect(await (await app.request("http://fn.test/legal/terms")).text()).toContain("Conditions d'utilisation");
  });

  it("mêmes sections dans les deux langues ; page inconnue : conditions", async () => {
    for (const p of LEGAL_PAGES) expect(legalTexts.en[p].sections.length).toBe(legalTexts.fr[p].sections.length);
    const res = await app.request("http://fn.test/legal/autre");
    expect(res.headers.get("location")).toBe("/legal/terms");
  });
});
