import { describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import {
  cleanNeeds,
  cleanServings,
  type CopilotDeps,
  type CopilotNeed,
  type CopilotStore,
  type Point,
} from "../src/copilot/routes.js";
import { HttpError } from "../src/lib/errors.js";

const zone = "a1000000-0000-4000-8000-000000000001";

class FakeStore implements CopilotStore {
  enabled = true;
  picked: CopilotNeed[] = [];
  point: Point | null | undefined;
  log: string[] = [];
  async context() {
    if (!this.enabled) throw new HttpError(422, "validation", "feature_disabled");
    return { provider: "openai", model: "m", params: {} };
  }
  async pick(_zone: string | null, needs: CopilotNeed[], point: Point | null) {
    this.picked = needs;
    this.point = point;
    return { item_count: needs.length, stores: [], missing: [] };
  }
  async proposed() {
    this.log.push("proposed");
  }
  async failed() {
    this.log.push("failed");
  }
  async listed(_user: string, count: number) {
    this.log.push(`listed:${count}`);
  }
}

const post = (deps: CopilotDeps | undefined, body: unknown) =>
  createApp({ verifyToken: async () => ({ id: "u1", claims: {} }), copilot: deps }).request(
    "http://fn.test/v1/copilot/propose",
    {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer t" },
      body: JSON.stringify(body),
    },
  );

describe("copilote", () => {
  it("intention → besoins nettoyés → panier chiffré par la base", async () => {
    const store = new FakeStore();
    const res = await post(
      {
        store,
        planner: {
          plan: async () => ({
            needs: [
              { label: " Gombo  frais ", query: "gombo", quantity: 2 },
              { label: "Huile", query: "x", quantity: 1 },
            ],
            servings: 4,
          }),
        },
      },
      { text: "Une sauce gombo pour 4", zone_id: zone },
    );
    expect(res.status).toBe(200);
    expect(store.picked).toEqual([{ label: "Gombo frais", query: "gombo", quantity: 2 }]);
    const body = (await res.json()) as { servings?: number; base_servings?: number };
    expect(body.servings).toBe(4);
    expect(body.base_servings).toBe(4);
    expect(store.log).toEqual(["proposed"]);
  });

  it("le point choisi va jusqu'à la base ; incomplet ou impossible : refusé (spec 120)", async () => {
    const store = new FakeStore();
    const planner = {
      plan: async () => ({ needs: [{ label: "Gombo", query: "gombo", quantity: 1 }], servings: null }),
    };
    const ask = (place: object) => post({ store, planner }, { text: "du gombo", zone_id: zone, ...place });
    expect((await ask({ latitude: 6.153, longitude: 1.219 })).status).toBe(200);
    expect(store.point).toEqual({ latitude: 6.153, longitude: 1.219 });
    expect((await ask({ latitude: null, longitude: null })).status).toBe(200);
    expect(store.point).toBeNull();
    expect((await ask({ latitude: 6.153 })).status).toBe(422);
    expect((await ask({ latitude: 96, longitude: 1 })).status).toBe(422);
  });

  it("IA en échec : 503 journalisé (retour à la recherche classique)", async () => {
    const store = new FakeStore();
    const res = await post(
      {
        store,
        planner: {
          plan: async () => {
            throw new Error("timeout");
          },
        },
      },
      { text: "Un anniversaire pour 20" },
    );
    expect(res.status).toBe(503);
    expect(store.log).toEqual(["failed"]);
  });

  it("flag coupé, texte vide, sans fournisseur", async () => {
    const store = new FakeStore();
    store.enabled = false;
    expect((await post({ store, planner: { plan: async () => ({ needs: [] }) } }, { text: "gombo" })).status).toBe(422);
    expect((await post({ store: new FakeStore() }, { text: " " })).status).toBe(422);
    expect((await post({ store: new FakeStore() }, { text: "gombo" })).status).toBe(503);
  });

  it("besoins : 7 au plus, quantité bornée", () => {
    const many = Array.from({ length: 9 }, (_, i) => ({ label: `p${i}`, query: `produit ${i}`, quantity: 40 }));
    const cleaned = cleanNeeds(many);
    expect(cleaned).toHaveLength(7);
    expect(cleaned[0]?.quantity).toBe(10);
  });

  it("personnes : entre 1 et 20, sinon rien", () => {
    expect(cleanServings(4)).toBe(4);
    expect(cleanServings(3.6)).toBe(4);
    expect(cleanServings(0)).toBeNull();
    expect(cleanServings(50)).toBeNull();
    expect(cleanServings(null)).toBeNull();
    expect(cleanServings(undefined)).toBeNull();
  });

  it("besoins : plafond réglable (listes de courses)", () => {
    const many = Array.from({ length: 30 }, (_, i) => ({ label: `p${i}`, query: `produit ${i}`, quantity: 1 }));
    expect(cleanNeeds(many, 15)).toHaveLength(15);
  });
});

const postList = (deps: CopilotDeps | undefined, body: unknown) =>
  createApp({ verifyToken: async () => ({ id: "u1", claims: {} }), copilot: deps }).request(
    "http://fn.test/v1/agent/list",
    {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer t" },
      body: JSON.stringify(body),
    },
  );

describe("assistant de courses", () => {
  it("description → articles nettoyés (15 au plus), sans boutique ni prix", async () => {
    const store = new FakeStore();
    let asked = 0;
    const res = await postList(
      {
        store,
        planner: {
          plan: async ({ max }) => {
            asked = max ?? 0;
            return {
              needs: Array.from({ length: 20 }, (_, i) => ({ label: ` Riz ${i} `, query: "riz", quantity: 3 })),
            };
          },
        },
      },
      { text: "Les courses de la semaine pour 4" },
    );
    expect(res.status).toBe(200);
    const body = (await res.json()) as { items: CopilotNeed[] };
    expect(asked).toBe(15);
    expect(body.items).toHaveLength(15);
    expect(body.items[0]).toEqual({ label: "Riz 0", query: "riz", quantity: 3 });
    expect(store.picked).toEqual([]);
    expect(store.log).toEqual(["listed:15"]);
  });

  it("IA en échec : 503 journalisé ; flag coupé : 422", async () => {
    const store = new FakeStore();
    const failing = { plan: async () => Promise.reject(new Error("timeout")) };
    expect((await postList({ store, planner: failing }, { text: "la semaine" })).status).toBe(503);
    expect(store.log).toEqual(["failed"]);
    const off = new FakeStore();
    off.enabled = false;
    expect((await postList({ store: off, planner: failing }, { text: "la semaine" })).status).toBe(422);
  });
});
