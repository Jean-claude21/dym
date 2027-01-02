#!/usr/bin/env node
// Comptes des testeurs (staging) : une cliente, une vendeuse et un livreur par ville, déjà remplis,
// avec des boutiques voisines. Tout passe par les fonctions du produit ; rejouable sans doublon.
//
//   DYM_TARGET=staging DATABASE_URL=… DYM_AUTH_URL=… DYM_FUNCTIONS_URL=… CREDENTIALS=fichier.json \
//     node db/scripts/demo-testers.mjs <rouen|paris|bourget|lome|abidjan> [--no-media]
//
// CREDENTIALS : { "rouen": "mot de passe", … }, hors du dépôt.
import { randomBytes, randomUUID, scryptSync } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const pg = createRequire(path.join(ROOT, 'functions/package.json'))('pg');
const { DATABASE_URL: url, DYM_AUTH_URL: authUrl, DYM_FUNCTIONS_URL: fnUrl, CREDENTIALS: credentials } = process.env;
const key = process.argv[2];
const media = !process.argv.includes('--no-media');
if (process.env.DYM_TARGET !== 'staging' || !url || !credentials || (media && (!authUrl || !fnUrl))) {
  console.error('Refus : exiger DYM_TARGET=staging, DATABASE_URL, CREDENTIALS, DYM_AUTH_URL et DYM_FUNCTIONS_URL.');
  process.exit(1);
}

const CITIES = {
  rouen: { country: 'FR', city: 'rouen', zone: 'saint-marc-martainville', phone: '+3361000010',
    client: 'Inès', vendor: 'Aminata', courier: 'Moussa', store: 'Les Délices d\'Aminata', address: '24 place Saint-Marc' },
  paris: { country: 'FR', city: 'paris', zone: 'paris-18', phone: '+3361000020',
    client: 'Nadia', vendor: 'Rokia', courier: 'Ibrahim', store: 'Chez Rokia', address: '12 rue Dejean' },
  bourget: { country: 'FR', city: 'paris', zone: 'le-bourget', phone: '+3361000030',
    newZone: { name: 'Le Bourget', latitude: 48.9353, longitude: 2.4255 },
    client: 'Sonia', vendor: 'Fanta', courier: 'Yacine', store: 'Le Marché de Fanta', address: '40 avenue de la Division Leclerc',
    neighbours: [['Épicerie du Bourget', 'Salimata', '8 rue Anizan Cavillon', 48.9321, 2.4239],
      ['Primeur de Drancy', 'Karim', '15 avenue Jean Jaurès', 48.9262, 2.4453]] },
  lome: { country: 'TG', city: 'lome', zone: 'tokoin', phone: '+2289000040',
    client: 'Afi', vendor: 'Ablavi', courier: 'Komi', store: 'Le Panier d\'Ablavi', address: 'Rue 41, Tokoin' },
  abidjan: { country: 'CI', city: 'abidjan', zone: 'cocody', phone: '+22507000050',
    client: 'Adjoua', vendor: 'Affoué', courier: 'Koffi', store: 'Les Saveurs d\'Affoué', address: 'Boulevard Latrille',
    neighbours: [['Marché de Cocody · Chez Aya', 'Aya', 'Rue des Jardins', 5.3585, -3.9905]] },
};
const C = CITIES[key];
if (!C) { console.error(`ville inconnue : ${key}`); process.exit(1); }
const password = JSON.parse(readFileSync(credentials, 'utf8'))[key];
if (!password || password.length < 10) { console.error('mot de passe absent du fichier CREDENTIALS'); process.exit(1); }
const fr = C.country === 'FR';

// [nom, rayon, unité FR, unité Afrique, prix FR (centimes), prix Afrique (F CFA), image]
const PRODUCTS = [
  ['Tomates fraîches', 'tomates', 'kilo', 'tas', 349, 500, 'products/tomates'],
  ['Gombo frais', 'legumes', 'demi_kilo', 'tas', 450, 300, 'products/gombo'],
  ['Oignons rouges', 'piments-oignons', 'kilo', 'tas', 229, 300, 'products/oignons'],
  ['Piment frais', 'piments-oignons', 'barquette', 'tas', 199, 100, 'products/piment'],
  ['Aubergines africaines', 'legumes', 'demi_kilo', 'tas', 399, 250, 'products/aubergines'],
  ['Adémè', 'feuilles', 'botte', 'botte', 279, 200, 'products/ademe'],
  ['Igname', 'tubercules', 'kilo', 'tas', 399, 600, 'aisles/tubercules'],
  ['Gari', 'cereales-farines', 'kilo', 'bol', 399, 500, 'products/gari'],
  ['Huile rouge', 'huiles-condiments', 'litre', 'litre', 699, 1200, 'products/huile-rouge'],
  ['Poisson fumé', 'poissons-fumes', 'piece', 'piece', 599, 700, 'products/poisson-fume'],
  ['Crevettes séchées', 'poissons-fumes', 'sachet', 'sachet', 499, 600, 'products/crevettes'],
  ['Jus de bissap', 'jus-maison', 'litre', 'litre', 450, 500, 'products/bissap'],
  ['Jus de gingembre', 'jus-maison', 'litre', 'litre', 450, 500, 'products/gingembre'],
  ['Pain de singe', 'fruits', 'sachet', 'sachet', 549, 400, 'products/baobab'],
];
const COMMENTS = ['Produits très frais, merci !', 'Livraison rapide et soignée.', 'Comme au pays !', 'Parfait, je recommande.'];

const db = new pg.Client({ connectionString: url.replace('sslmode=require', 'sslmode=verify-full') });
await db.connect();
const q = async (sql, p = []) => (await db.query(sql, p)).rows;
const one = async (sql, p = []) => (await q(sql, p))[0];
const as = (id) => q("select set_config('request.jwt.claims', $1, false)", [id ? JSON.stringify({ sub: id, role: 'authenticated' }) : '']);
const param = (v) => (v && typeof v === 'object' && !(Array.isArray(v) && typeof v[0] === 'string') ? JSON.stringify(v) : v);
async function rpc(user, fn, named = {}, schema = 'public') {
  await as(user.id);
  const names = Object.keys(named);
  return (await one(`select ${schema}.${fn}(${names.map((n, i) => `${n} => $${i + 1}`).join(', ')}) as r`,
    names.map((n) => param(named[n])))).r;
}

const hash = (plain) => {
  const salt = randomBytes(16).toString('hex');
  return `${salt}:${scryptSync(plain.normalize('NFKC'), salt, 64, { N: 16384, r: 16, p: 1, maxmem: 128 * 16384 * 32 }).toString('hex')}`;
};
const phone = (n) => `${C.phone}${n}`;

async function account(role, name, zone, app, login) {
  const email = `${key}.${role}.dym@example.com`;
  let user = await one('select id from neon_auth."user" where lower(email) = $1', [email]);
  if (!user) {
    user = { id: randomUUID() };
    await q(`insert into neon_auth."user" (id, name, email, "emailVerified", "createdAt", "updatedAt")
             values ($1, $2, $3, true, now(), now())`, [user.id, name, email]);
  }
  if (login) {
    const done = await q(`update neon_auth.account set password = $2, "updatedAt" = now()
      where "userId" = $1 and "providerId" = 'credential' returning id`, [user.id, hash(password)]);
    if (!done.length) {
      await q(`insert into neon_auth.account (id, "accountId", "providerId", "userId", password, "createdAt", "updatedAt")
               values ($1, $2::text, 'credential', $2::uuid, $3, now(), now())`, [randomUUID(), user.id, hash(password)]);
    }
  }
  const person = { id: user.id, email, name };
  await rpc(person, 'complete_profile', { p_first_name: name, p_zone_id: zone.id, p_app: app, p_locale: 'fr' });
  await rpc(person, 'accept_terms', { p_app: app });
  return person;
}

// ------------------------------------------------------------ lieu
const city = await one('select id from public.cities where country_code = $1 and slug = $2', [C.country, C.city]);
const findZone = () => one('select id, latitude, longitude from public.zones where city_id = $1 and slug = $2', [city.id, C.zone]);
let zone = await findZone();
if (!zone && C.newZone) {
  await q(`insert into public.zones (city_id, slug, name, is_active, latitude, longitude) values ($1, $2, $3, true, $4, $5)`,
    [city.id, C.zone, C.newZone.name, C.newZone.latitude, C.newZone.longitude]);
  zone = await findZone();
}
const [lat, lng] = [Number(zone.latitude), Number(zone.longitude)];
// Un livreur sert vingt quartiers au plus : les plus proches.
const near = (await q(`select id from public.zones where city_id = $1 and is_active and latitude is not null
  order by app.distance_m(latitude, longitude, $2, $3) limit 20`, [city.id, lat, lng])).map((z) => z.id);
const cash = (await one(`select id from public.payment_methods where country_code = $1 and provider_code = 'cash' and is_active`, [C.country])).id;

// ------------------------------------------------------------ boutiques
async function session(person) {
  const headers = { 'Content-Type': 'application/json', Origin: 'http://localhost:5556' };
  for (let n = 0; n < 6; n++) {
    const r = await fetch(`${authUrl}/sign-in/email`, { method: 'POST', headers, body: JSON.stringify({ email: person.email, password }) });
    if (r.status === 429) { await new Promise((done) => setTimeout(done, 8000)); continue; }
    if (!r.ok) throw new Error(`connexion ${person.email} : ${r.status}`);
    const cookie = r.headers.getSetCookie().map((c) => c.split(';')[0]).join('; ');
    return (await (await fetch(`${authUrl}/token`, { headers: { ...headers, Cookie: cookie } })).json()).token;
  }
  throw new Error('connexion refusée : trop de demandes');
}
async function upload(token, route, image) {
  const up = await fetch(`${fnUrl}/v1/${route}`, { method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ content_type: 'image/webp' }) });
  if (!up.ok) throw new Error(`envoi ${route} : ${up.status}`);
  const target = await up.json();
  const put = await fetch(target.upload_url, { method: 'PUT', headers: { 'Content-Type': 'image/webp' },
    body: readFileSync(path.join(ROOT, 'apps/dym_gallery/assets/demo', `${image}.webp`)) });
  if (!put.ok) throw new Error(`dépôt de l'image : ${put.status}`);
  return target;
}

async function openStore(owner, name, address, at, count) {
  const known = await one('select id, status from public.stores where owner_id = $1', [owner.id]);
  if (!known) await rpc(owner, 'start_store', { p_name: name, p_description: 'Produits frais et plats du pays, préparés chaque jour.' });
  const cat = async (slug) => (await one('select id from public.categories where slug = $1', [slug])).id;
  if (known?.status !== 'active') {
    await rpc(owner, 'update_store', { p_patch: { origin: 'magasin', zone_id: zone.id, main_category_id: await cat('legumes'),
      prep_time_minutes: 20, offers_pickup: true } });
    await rpc(owner, 'set_store_pickup_address', { p_address: address, p_landmark: 'Devanture verte', p_latitude: at[0],
      p_longitude: at[1], p_contact_phone: phone('01') });
    await rpc(owner, 'set_store_delivery_zones', { p_zone_ids: near });
    await rpc(owner, 'set_store_payment_methods', { p_method_ids: (await q(
      'select id from public.payment_methods where country_code = $1 and is_active', [C.country])).map((m) => m.id) });
    await rpc(owner, 'set_store_hours', { p_hours: [1, 2, 3, 4, 5, 6, 7].map((d) => ({ weekday: d, opens_at: '00:00', closes_at: '23:59' })) });
    await rpc(owner, 'publish_store');
  }
  const store = { ...(await one('select id from public.stores where owner_id = $1', [owner.id])), owner };
  const have = new Set((await q(`select name from public.products where store_id = $1 and status = 'published'`, [store.id])).map((p) => p.name));
  const missing = PRODUCTS.slice(0, count).filter((p) => !have.has(p[0]));
  const token = media && missing.length ? await session(owner) : null;
  const photos = await Promise.all(missing.map((p) => (token ? upload(token, 'catalog/photo-uploads', p[6]) : null)));
  for (const [i, [pName, slug, uFr, uAf, pFr, pAf]] of missing.entries()) {
    const id = randomUUID();
    const unit = await one('select id from public.units where country_code = $1 and code = $2', [C.country, fr ? uFr : uAf]);
    await rpc(owner, 'save_product', { p_product: { id, name: pName, category_id: await cat(slug), unit_id: unit.id,
      price_minor: fr ? pFr : pAf, photo_keys: [photos[i]?.object_key ?? `stores/${store.id}/products/${id}.webp`],
      variants: [{ id: randomUUID(), label: 'Standard', price_minor: fr ? pFr : pAf, stock_quantity: 60 }] } });
    await rpc(owner, 'publish_product', { p_id: id });
  }
  store.products = await q(`select p.id, v.id as variant from public.products p join public.product_variants v on v.product_id = p.id
    where p.store_id = $1 and p.status = 'published' order by p.created_at`, [store.id]);
  if (media && !(await one(`select 1 from public.contents where store_id = $1 and kind = 'story' and created_at > now() - interval '12 hours'`, [store.id]))) {
    const mine = token ?? await session(owner);
    for (const [image, caption] of [['stores/etal-akossiwa', 'Arrivage de ce matin'], ['products/bissap', 'Bissap frais, fait maison']]) {
      const s = await upload(mine, 'content/uploads', image);
      await rpc(owner, 'save_content', { p_content: { id: s.content_id, kind: 'story', media_key: s.object_key, caption,
        product_ids: store.products.slice(0, 3).map((p) => p.id) } });
    }
  }
  return store;
}

// ------------------------------------------------------------ commandes
async function order(client, store, seed) {
  await rpc(client, 'cart_clear');
  for (let i = 0; i < 3; i++) await rpc(client, 'cart_add', { p_variant: store.products[(seed + i * 3) % store.products.length].variant, p_quantity: 1 + ((seed + i) % 2) });
  const address = await one('select id from public.customer_addresses where user_id = $1 and is_default', [client.id]);
  await as(client.id);
  await q('select app.place_order($1, $2, $3, now(), $4)', [client.id, randomUUID(),
    { payment_method_id: cash, substitution_allowed: true, address_id: address.id, modes: { [store.id]: 'delivery' } }, ['simulator']]);
  return (await one(`select o.id from public.orders o join public.purchases p on p.id = o.purchase_id
    where p.user_id = $1 order by o.created_at desc limit 1`, [client.id])).id;
}
async function vendorSteps(store, id, ...steps) {
  let from = 'pending';
  for (const to of steps) { await as(store.owner.id); await q('select app.transition_order($1, $2, $3, $4)', [store.owner.id, id, to, from]); from = to; }
}
async function delivered(client, store, courier, seed, days) {
  const id = await order(client, store, seed);
  await vendorSteps(store, id, 'accepted', 'preparing', 'ready');
  if (courier) {
    await rpc(courier, 'accept_mission', { p_order: id });
    // La vendeuse remet le colis en lisant le code du livreur.
    const pickup = await rpc(courier, 'my_pickup_code', { p_order: id });
    const handed = await rpc(store.owner, 'store_confirm_pickup', { p_order: id, p_code: pickup });
    if (!handed.ok) throw new Error('récupération refusée');
    const { handover_code: code } = await one('select handover_code from public.orders where id = $1', [id]);
    const done = await rpc(courier, 'courier_deliver', { p_order: id, p_code: code });
    if (!done.ok) throw new Error('remise refusée');
  } else {
    await as(store.owner.id);
    await q('select app.transition_order($1, $2, $3, $4)', [store.owner.id, id, 'out_for_delivery', 'ready']);
    await q('select app.transition_order($1, $2, $3, $4)', [store.owner.id, id, 'delivered', 'out_for_delivery']);
  }
  if (seed % 3 !== 2) {
    await as(client.id);
    await q('select app.leave_review($1, $2, $3, $4, $5)', [client.id, id, seed % 4 === 3 ? 4 : 5, ['fresh'], COMMENTS[seed % COMMENTS.length]]);
  }
  if (days) {
    const iv = `${days} days`;
    await q(`update public.orders set created_at = created_at - $2::interval, accepted_at = accepted_at - $2::interval,
      preparing_at = preparing_at - $2::interval, ready_at = ready_at - $2::interval, out_for_delivery_at = out_for_delivery_at - $2::interval,
      delivered_at = delivered_at - $2::interval, cash_collected_at = cash_collected_at - $2::interval where id = $1`, [id, iv]);
    await q('update public.order_status_events set occurred_at = occurred_at - $2::interval where order_id = $1', [id, iv]);
    await q(`update public.purchases p set created_at = p.created_at - $2::interval from public.orders o where o.id = $1 and p.id = o.purchase_id`, [id, iv]);
  }
}

// ------------------------------------------------------------ déroulé
const client = await account('cliente', C.client, zone, 'client', true);
const vendor = await account('vendeuse', C.vendor, zone, 'vendor', true);
const courier = await account('livreur', C.courier, zone, 'delivery', true);
const buyers = [await account('voisine1', 'Mariam', zone, 'client', false), await account('voisine2', 'Estelle', zone, 'client', false)];
const store = await openStore(vendor, C.store, C.address, [lat + 0.004, lng + 0.003], PRODUCTS.length);
for (const [i, [name, owner, address, sLat, sLng]] of (C.neighbours ?? []).entries()) {
  const who = await account(`boutique${i + 1}`, owner, zone, 'vendor', true);
  await openStore(who, name, address, [sLat, sLng], 10);
}
for (const [i, person] of [client, ...buyers].entries()) {
  if (await one('select 1 from public.customer_addresses where user_id = $1', [person.id])) continue;
  await rpc(person, 'save_address', { p_address: { id: randomUUID(), kind: 'home', label: 'Maison', zone_id: zone.id,
    landmark: 'Portail bleu, 2e porte', phone: phone(`1${i}`), latitude: lat - 0.003 * (i + 1), longitude: lng + 0.002 * i, is_default: true } });
}
await rpc(courier, 'become_courier', { p_name: C.courier, p_phone: phone('20'), p_vehicle: fr ? 'bike' : 'moto', p_zones: near });
if ((await one('select status from public.courier_profiles where user_id = $1', [courier.id])).status !== 'active') throw new Error('livreur non actif');
await rpc(courier, 'set_courier_online', { p_online: true });

await rpc(client, 'wallet_topup_simulated', { p_amount_minor: fr ? 15000 : 50000, p_key: (await one('select md5($1)::uuid as k', [client.email])).k });
if (!(await one('select 1 from public.favorite_stores where user_id = $1', [client.id]))) {
  await rpc(client, 'toggle_favorite', { p_kind: 'store', p_id: store.id });
  for (const p of store.products.slice(0, 4)) await rpc(client, 'toggle_favorite', { p_kind: 'product', p_id: p.id });
}
const before = (await one(`select count(*)::int as n from public.orders where store_id = $1 and status = 'delivered'`, [store.id])).n;
if (before < 10) {
  const past = [[client, 24], [buyers[0], 19], [client, 15], [buyers[1], 11], [buyers[0], 8], [client, 5], [buyers[1], 3], [client, 1], [buyers[0], 1], [buyers[1], 0]];
  for (const [i, [who, days]] of past.entries()) if (i >= before) await delivered(who, store, i % 2 ? courier : null, i, days);
  await as(client.id);
  const talk = (await one('select app.start_conversation($1, $2) as r', [client.id, store.id])).r;
  for (const [who, text] of [[client, 'Bonjour, avez-vous du gombo frais aujourd\'hui ?'], [vendor, `Bonjour ${C.client} ! Oui, arrivé ce matin.`], [client, 'Parfait, je commande.']]) {
    await as(who.id);
    await q('select app.send_message($1, $2, $3, $4, null, null, $5)', [who.id, talk.id, 'text', text, randomUUID()]);
  }
}
// Du travail en attente : deux commandes à accepter, une en préparation, une course à prendre.
const open = Object.fromEntries((await q(`select status, count(*)::int as n from public.orders where store_id = $1 group by 1`, [store.id])).map((r) => [r.status, r.n]));
for (let i = open.pending ?? 0; i < 2; i++) await order(buyers[i % 2], store, i);
if (!open.preparing) await vendorSteps(store, await order(client, store, 4), 'accepted', 'preparing');
if (!open.ready) await vendorSteps(store, await order(buyers[0], store, 5), 'accepted', 'preparing', 'ready');

// ------------------------------------------------------------ contrôle
const missions = await rpc(courier, 'available_missions');
const seen = await one(`select count(*)::int as stores, coalesce(sum((select count(*) from public.products p where p.store_id = s.id and p.status = 'published')), 0)::int as products
  from public.stores s where s.status = 'active' and s.is_open and app.store_reaches_point(s.id, $1, $2)`, [lat, lng]);
const counts = await one(`select count(*)::int as orders, count(*) filter (where status = 'delivered')::int as delivered,
  (select count(*)::int from public.reviews r join public.orders x on x.id = r.order_id where x.store_id = $1) as reviews from public.orders where store_id = $1`, [store.id]);
await as(null);
console.log(JSON.stringify({ key, store: C.store, ...seen, ...counts, missions: missions.length }));
if (!missions.length || !seen.stores) process.exitCode = 1;
await db.end();
