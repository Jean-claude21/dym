"""Les quatre apps ensemble et les cartes (spec 121) : critères A, B et C."""
import re
import subprocess
import sys
import threading
import time
import urllib.parse

import maps
from admin import Admin
from phone import Phone, report, run_step, save_logs

STORE, DOOR = (6.1530, 1.2190), (6.1680, 1.2260)
APPROACH = (6.1480, 1.2140)
c, v, l = Phone('client'), Phone('vendor'), Phone('delivery')
for p in (c, v, l):
    p.adb('logcat', '-G', '16M')
    p.adb('logcat', '-c')
    for perm in ('ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION'):
        p.sh(f'pm grant {p.pkg} android.permission.{perm}')
c.gps(*DOOR)
v.gps(*STORE)
l.gps(*APPROACH)
a = None
everyone = [c, v, l]
seen = {}


# Sans ces étapes, les suivantes ne prouveraient rien.
VITAL = {'0', 'A1', 'A4', 'A5'}


def finish():
    save_logs([c, v, l])
    if a:
        a.close()
    slow = [f'{p.who} : {x}' for p in (c, v, l) for x in p.frozen()]
    print('\n'.join(['Blocages de nos apps :', *slow]) if slow else 'Aucun blocage de nos apps')
    sys.exit(report() or bool(slow))


def step(n, title, fn):
    ok = run_step(everyone, n, title, fn)
    if not ok and n in VITAL:
        print(f'Arrêt : {n} est indispensable à la suite')
        finish()
    return ok


def within(value, limit, what):
    assert value <= limit, f'{what} : {value} s, limite {limit} s'
    return f'{what} : {value} s'


def home(p, rx):
    """Revient à la racine de l'app, puis ouvre l'onglet."""
    for _ in range(5):
        n = [x for x in p.nodes() if re.search(rx, x[0])]
        if n:
            b = max(n, key=lambda x: x[2][1])[2]
            if b[1] > p.d.window_size()[1] * 0.85:
                p.d.click((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
                time.sleep(2)
                return
        p.d.press('back')
        time.sleep(1.5)
    raise AssertionError(f'{p.who} : onglet « {rx} » introuvable')


def sign_in():
    global a
    for p in everyone:
        # Certains téléphones simulés démarrent sans Wi-Fi et perdent leurs notifications.
        p.sh('svc wifi enable; svc data enable')
        t0 = time.time()
        while 'Wifi is connected' not in p.sh('cmd wifi status') and time.time() - t0 < 60:
            time.sleep(2)
        print(f'{p.who} : Wi-Fi', 'connecté' if 'Wifi is connected' in p.sh('cmd wifi status') else 'ABSENT')
        p.fresh()
        for perm in ('ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'POST_NOTIFICATIONS', 'CAMERA'):
            p.sh(f'pm grant {p.pkg} android.permission.{perm}')
        p.login()
    c.wait('Accueil', 40)
    v.wait('Commandes', 40)
    l.wait('Missions', 40)
    a = Admin()
    everyone.append(a)
    a.login()


def order(watch=None):
    """La cliente cherche, ajoute et commande en cash ; [watch] observe un autre téléphone dès l'envoi."""
    home(c, r'^Accueil')
    c.tap('Cherche tomates', 40)
    time.sleep(2)
    c.type(0, 'zogbon')
    c.sh('input keyevent ENTER')
    time.sleep(4)
    c.sh('input keyevent 111')
    c.tap(r'Zogbon du matin', 30)
    # « Ajouter · prix », pas « Ajouter aux favoris ».
    c.tap(r'^Ajouter ·', 30)
    c.shot('ajout')
    time.sleep(3)
    if c.find('Voir le panier'):
        c.tap('Voir le panier')
    else:
        home(c, r'^Panier')
    c.wait(r'^Commander ·', 30)
    c.shot('panier')
    seen['panier'] = c.text()
    c.tap(r'^Commander ·')
    seen['t0'] = time.time()
    if watch:
        watch.start()
    c.wait(r'Commande envoyée', 40)


def a1():
    def watch():
        # La vendeuse est lue en même temps que la cliente : l'attente de l'une ne compte pas pour l'autre.
        try:
            v.wait('Nouvelle commande', 40)
            seen['alerte'] = round(time.time() - seen['t0'], 1)
        except Exception as error:
            seen['alerte_erreur'] = error

    thread = threading.Thread(target=watch, daemon=True)
    order(thread)
    seen['envoyee'] = c.text()
    thread.join(60)


def a2():
    assert 'alerte' in seen, f"aucune alerte chez la vendeuse ({seen.get('alerte_erreur')})"
    return within(seen['alerte'], 10, 'alerte après « Commander », au plus')


def a3():
    try:
        s = a.wait('Essai livraison', 5)
    except AssertionError:
        a.menu('Commandes')
        s = a.wait('Essai livraison', 60)
    a.shot('commande')
    return within(s, 60, 'admin')


def a4():
    c.tap('Suivre ma commande')
    c.wait('En attente de la boutique', 20)
    v.tap('Voir la commande')
    v.tap('^Accepter$', 30)
    return within(c.wait('Confirmée|En préparation|Accept', 40), 15, 'cliente prévenue')


def a5():
    if l.find('Tu es hors ligne|^Hors ligne'):
        b = l.find('Hors ligne|En ligne')[2]
        l.d.click(l.d.window_size()[0] - 110, (b[1] + b[3]) // 2)
        time.sleep(3)
    # Le staging propose aussi des courses de démonstration : la nôtre seulement.
    # « Essai livraison · » : la carte, et non la notification qui dit la même chose.
    s = l.wait('Essai livraison ·', 70)
    l.scroll_to('Essai livraison ·')
    time.sleep(8)
    l.shot('course_proposee')
    seen['mission'] = l.text()
    card = l.find('Essai livraison ·')[2]
    button = next(b for t, _, b in l.nodes()
                  if t.startswith('Accepter la course') and card[1] < b[1] < card[3])
    l.d.click((button[0] + button[2]) // 2, (button[1] + button[3]) // 2)
    l.wait('Course en cours', 30)
    l.wait('Récupérer chez / Essai livraison', 20)
    return within(s, 60, 'course proposée')


def a6():
    s = c.wait('Kodjo', 40)
    v.scroll_to('Kodjo')
    return within(s, 20, 'nom du livreur chez la cliente')


def a7():
    v.scroll_to('Commencer la préparation', up=True) if not v.find('Commencer la préparation') else None
    v.tap('Commencer la préparation')
    v.tap('Marquer prête', 30)
    s = c.wait(r'Prête', 70)
    t = l.wait('Code de récupération', 70)
    return within(max(s, t), 60, f'prête (cliente {s} s, livreur {t} s)')


def map_box(p, label, up=False):
    b = p.scroll_to(label, up=up)
    h = p.d.window_size()[1]
    if b[3] > h * 0.88:
        p.d.swipe(40, h * 0.7, 40, h * 0.45, 0.3)
        time.sleep(1.5)
        b = p.find(label)[2]
    assert b[3] - b[1] > 250, f'zone de carte trop petite : {b}'
    time.sleep(8)
    return p.find(label)[2]


def check_map(p, label, name, courier=True):
    image = maps.crop(p, map_box(p, label), name)
    ok, detail = maps.drawn(image)
    assert ok, f'fond non tracé ({detail})'
    where = maps.spot(image, maps.PINS['livreur'])
    assert where or not courier, f'épingle du livreur absente ({detail})'
    return image, where, detail


def wait_pin(p, label, secs):
    """Secondes avant que l'épingle du livreur soit sur la carte de [p]."""
    box, t0 = map_box(p, label), time.time()
    while time.time() - t0 < secs:
        if maps.spot(p.d.screenshot().convert('RGB').crop(tuple(box)), maps.PINS['livreur']):
            return round(time.time() - t0, 1)
        time.sleep(1)
    raise AssertionError(f'{p.who} : livreur absent de la carte après {secs} s')


def b4():
    # La position part dès que la course commence : 20 s au plus chez la vendeuse.
    seen_at = wait_pin(v, 'Suivi de la livraison', 20)
    _, w1, d1 = check_map(l, 'Suivi de la livraison', 'livreur')
    _, w2, d2 = check_map(v, 'Suivi de la livraison', 'vendeuse')
    return f'livreur visible en {seen_at} s ; livreur {d1}, vendeuse {d2}'


def b5():
    l.scroll_to('^Itinéraire', up=True)
    l.tap('^Itinéraire')
    time.sleep(6)
    log = l.adb('logcat', '-d')
    l.shot('itineraire')
    m = re.search(r'dat=(\S*(?:openstreetmap|geo:|google\.\w+/maps)\S*)', urllib.parse.unquote(log))
    top = l.sh('dumpsys activity activities | grep -m1 -E "topResumedActivity|mResumedActivity"')
    l.sh('am start -n ' + l.pkg + '/.MainActivity')
    time.sleep(3)
    assert m or l.pkg not in top, f'rien ne s\'ouvre ({top.strip()[:120]})'
    return f'ouvre {(m.group(1) if m else top.strip())[:110]}'


def a8():
    l.tap('Code de récupération', 30)
    l.wait('Montre ce code', 20)
    code = next(re.sub(r'\D', '', t) for t, _, _ in l.nodes() if re.fullmatch(r'\d{3} ?\d{3}', t.strip()))
    # Bouton fixé en bas de l'écran : pas de défilement.
    v.tap('Scanner le code du livreur')
    time.sleep(4)
    v.shot('scanner')
    v.type(0, code)
    v.sh('input keyevent 111')
    v.tap('^Valider$', 20)
    s = c.wait('En route', 40)
    l.d.press('back')
    return within(s, 20, 'en route chez la cliente')


def b2():
    c.scroll_to('Suivi', up=True) if not c.find('Suivi de la livraison|Suivi en direct') else None
    image, where, detail = check_map(c, 'Suivi de la livraison|Suivi en direct', 'suivi')
    route = maps.route_drawn(image)
    assert route > 0.2, f'itinéraire absent ({route:.0%} de la hauteur)'
    seen['avant'] = (image, where)
    # L'heure annoncée suit le livreur (à 3 km ici), et non l'estimation du départ (50 min).
    c.scroll_to('Arrive|En route', up=True)
    c.wait(r'dans ([1-9]|1\d|2[0-5]) min', 75)
    left = re.search(r'dans (\d+) min', c.find(r'dans \d+ min')[0]).group(1)
    return f'{detail}, itinéraire sur {route:.0%} de la hauteur, arrive dans {left} min'


def b3():
    before = c.d.screenshot().convert('RGB').crop(tuple(c.find('Suivi de la livraison|Suivi en direct')[2]))
    l.gps(6.1610, 1.2225)
    t0 = time.time()
    while time.time() - t0 < 100:
        time.sleep(4)
        now = c.d.screenshot().convert('RGB').crop(tuple(c.find('Suivi de la livraison|Suivi en direct')[2]))
        p0, p1 = (maps.spot(i, maps.PINS['livreur']) for i in (before, now))
        if p0 and p1 and abs(p0[0] - p1[0]) + abs(p0[1] - p1[1]) > 25:
            now.save('essai/carte_bouge_client.png')
            return within(round(time.time() - t0), 60, f'épingle {p0} → {p1}')
    raise AssertionError('l\'épingle n\'a pas bougé en 100 s')


def b8():
    """Le livreur se guide avec une autre app : la cliente le voit toujours avancer."""
    l.scroll_to('^Itinéraire', up=True)
    l.tap('^Itinéraire')
    time.sleep(5)
    top = l.sh('dumpsys activity activities | grep -m1 -E "topResumedActivity|mResumedActivity"')
    assert l.pkg not in top, 'l\'app livreur est restée devant'
    note = bool(l.note_keys('Course en cours'))
    # Assez longtemps pour qu'Android coupe une app sans service visible.
    time.sleep(75)
    l.shot('autre_app')
    before = c.d.screenshot().convert('RGB').crop(tuple(c.find('Suivi de la livraison|Suivi en direct')[2]))
    l.gps(6.1560, 1.2200)
    t0 = time.time()
    moved = None
    while time.time() - t0 < 100 and not moved:
        time.sleep(4)
        now = c.d.screenshot().convert('RGB').crop(tuple(c.find('Suivi de la livraison|Suivi en direct')[2]))
        p0, p1 = (maps.spot(i, maps.PINS['livreur']) for i in (before, now))
        if p0 and p1 and abs(p0[0] - p1[0]) + abs(p0[1] - p1[1]) > 25:
            moved = f'épingle {p0} → {p1}', round(time.time() - t0)
    l.sh('am start -n ' + l.pkg + '/.MainActivity')
    time.sleep(3)
    assert moved, 'la cliente ne voit plus le livreur avancer'
    assert note, 'aucune notification de suivi chez le livreur'
    return within(moved[1], 60, moved[0])


def b6():
    # Chrome s'ouvre sans son écran de bienvenue : l'adresse partagée se lit dans sa barre.
    c.sh('am set-debug-app --persistent com.android.chrome')
    c.sh('echo "chrome --disable-fre --no-first-run --no-default-browser-check" > /data/local/tmp/chrome-command-line')
    c.scroll_to('Partager le suivi')
    c.tap('Partager le suivi')
    time.sleep(5)
    c.tap('^No thanks$', 4) if c.find('^No thanks$') else None
    time.sleep(3)
    c.shot('partage')
    found = re.search(r'https://\S+?/t/[A-Za-z0-9_-]{20,64}', urllib.parse.unquote(c.text()))
    clip = found.group(0) if found else ''
    if not clip:
        clip = re.search(r'https://\S+/t/[A-Za-z0-9_-]{20,64}',
                         urllib.parse.unquote(c.adb('logcat', '-d')) + (c.d.clipboard or '')) or ''
        clip = clip.group(0) if clip else ''
    c.d.press('back')
    c.sh(f'am start -n {c.pkg}/.MainActivity')
    assert clip, 'lien de suivi introuvable'
    page = a.browser.new_context(viewport={'width': 412, 'height': 860}, locale='fr-FR').new_page()
    page.goto(clip)
    time.sleep(12)
    page.screenshot(path='essai/lien_public.png')
    pins, status = page.locator('.pin').count(), page.locator('#status').inner_text()
    eta = page.locator('#eta').inner_text()
    page.close()
    assert pins == 3 and 'En route' in status, f'{pins} épingles, « {status} »'
    return f'{pins} épingles, « {status} », {eta}'


def b9():
    """Quitter l'app puis revenir : le fond de carte est là et le livreur bouge encore."""
    c.scroll_to('Arrive|En route', up=True)
    for turn in range(5):
        c.d.press('home')
        time.sleep(3)
        c.sh(f'am start -n {c.pkg}/.MainActivity')
        time.sleep(4)
        image, where, detail = check_map(c, 'Suivi de la livraison|Suivi en direct', f'retour_{turn}')
    l.gps(6.1610, 1.2215)
    t0 = time.time()
    while time.time() - t0 < 75:
        time.sleep(3)
        image, now, detail = check_map(c, 'Suivi de la livraison|Suivi en direct', 'retour_bouge')
        if now and where and abs(now[0] - where[0]) + abs(now[1] - where[1]) > 20:
            return f'5 retours, {detail}, livreur {where} → {now} : {round(time.time() - t0)} s'
    raise AssertionError(f'livreur figé après le retour ({where})')


def c5():
    c.scroll_to('Arrive|En route', up=True)
    c.sh('svc wifi disable; svc data disable')
    try:
        time.sleep(25)
        c.shot('sans_reseau')
        check_map(c, 'Suivi de la livraison|Suivi en direct', 'sans_reseau')
        offline = bool(c.find('Pas de connexion|hors ligne|Hors ligne'))
        kept = bool(c.find('Code de remise')) and bool(c.find('Suivi de la livraison'))
        l.gps(6.1650, 1.2245)
    finally:
        # Toujours rétabli : sinon tous les critères suivants échouent à tort.
        c.sh('svc wifi enable; svc data enable')
    time.sleep(35)
    c.scroll_to('Arrive|En route', up=True)
    assert c.find('En route'), 'suivi perdu après le retour du réseau'
    assert not c.find('Pas de connexion'), 'message de coupure resté affiché'
    assert kept, 'carte ou code de remise perdus pendant la coupure'
    assert offline, 'aucun message pendant la coupure'
    check_map(c, 'Suivi de la livraison|Suivi en direct', 'apres_coupure')
    return 'message affiché, carte et code gardés, puis suivi à jour'


def a9():
    c.scroll_to('Code de remise', up=True)
    # Le numéro du livreur est dans le même bloc : le code est ce qui suit la phrase d'aide.
    line = next(t for t, _, _ in c.nodes() if 'Code de remise' in t)
    code = re.sub(r'\D', '', re.search(r'Code de remise.*?(\d ?\d ?\d ?\d)\s*$', line).group(1))
    l.gps(*DOOR)

    def hand(value):
        l.scroll_to('Commande remise', up=True)
        l.tap('Commande remise')
        l.wait('Code de remise', 20)
        for digit in value:
            l.tap(f'^{digit}$', 10)
        l.tap('Valider la remise')

    hand('0000' if code != '0000' else '1111')
    l.wait('Code incorrect', 20)
    time.sleep(5)
    hand(code)
    s = c.wait('Livrée', 40)
    t = v.wait('Livrée', 60)
    home(l, 'Historique')
    l.wait('Essai livraison', 30)
    a.reload()
    a.menu('Commandes')
    a.wait('Livrée', 60)
    return within(max(s, t), 60, f'livrée (cliente {s} s, vendeuse {t} s)')


def a10():
    """Relève les montants affichés ; ils sont comparés à la base après l'essai."""
    home(l, 'Gains')
    time.sleep(4)
    l.shot('gains')
    v.shot('commande_livree')
    c.shot('commande_livree')
    money = lambda t: re.findall(r'\d[\d\s\u202f\u00a0]*\s?F\b', t)
    total = re.search(r'Commander · ([\d\s\u202f\u00a0]+)', seen['panier'])
    assert total, 'total du panier illisible'
    digits = re.sub(r'\D', '', total.group(1))
    for p in (c, v):
        assert digits in re.sub(r'[\s\u202f\u00a0]', '', p.text()) or digits in re.sub(
            r'[\s\u202f\u00a0]', '', seen.get('envoyee', '')), f'{p.who} : total {digits} absent'
    assert 'Aucune course' not in l.text(), 'aucune course comptée chez le livreur'
    return f'total {digits} ; livreur : {money(l.text())[:6]}'


def b1():
    home(c, r'^Marché')
    time.sleep(3)
    for label in ('^Carte', 'Voir la carte', 'Carte'):
        if c.find('Carte des boutiques'):
            break
        if c.find(label):
            c.tap(label)
            time.sleep(4)
    box = c.find('Carte des boutiques')
    assert box, 'carte des boutiques introuvable'
    time.sleep(12)
    image = maps.crop(c, box[2], 'boutiques')
    ok, detail = maps.drawn(image)
    assert ok, f'fond non tracé ({detail})'
    for x, y in maps.marks(image):
        c.d.click(box[2][0] + x, box[2][1] + y)
        time.sleep(3)
        if c.find('Voir la boutique'):
            c.shot('fiche_carte')
            return f'{detail}, fiche ouverte au toucher'
    raise AssertionError(f'aucune épingle n\'ouvre de fiche ({detail})')


def c6():
    """Conversation de la livraison : cliente → vendeuse, puis vendeuse → cliente."""
    c.scroll_to('Discuter avec la boutique')
    c.tap('Discuter avec la boutique')
    v.scroll_to('Discuter avec la cliente')
    v.tap('Discuter avec la cliente')
    time.sleep(4)

    def send(sender, receiver, text):
        sender.type(-1, text)
        sender.sh('input keyevent 111')
        sender.tap('^Envoyer$', 15)
        return receiver.wait(text, 40)

    s, t = send(c, v, 'Portail-bleu'), send(v, c, 'Bien-recu')
    c.shot('messages')
    v.shot('messages')
    for p in (c, v):
        p.d.press('back')
        time.sleep(2)
    return within(max(s, t), 10, f'cliente → vendeuse {s} s, retour {t} s')


def b7():
    """Serveur d'itinéraires coupé chez la vendeuse : ligne droite, sans message d'erreur."""
    host = re.search(r'"DYM_FUNCTIONS_URL": *"https://([^/"]+)', open('config/staging.json').read()).group(1)
    v.adb('root')
    time.sleep(6)
    v.adb('wait-for-device')
    rule = f'OUTPUT -p tcp --dport 443 -m string --string {host} --algo bm -j REJECT --reject-with tcp-reset'
    out = v.sh(f'iptables -I {rule}; ip6tables -I {rule}; iptables -S OUTPUT')
    assert host in out, f'coupure impossible : {out[:150]}'
    try:
        # Loin de la porte : la ligne droite doit se voir.
        l.gps(6.1545, 1.2150)
        time.sleep(40)
        v.kill()
        v.launch()
        v.wait('Commandes', 60)
        home(v, r'^Commandes')
        v.tap('^En cours', 30)
        v.tap('En route', 30)
        image, _, detail = check_map(v, 'Suivi de la livraison', 'sans_itineraire')
        share = maps.route_drawn(image, green=(0x76, 0x96, 0x8A))
        assert not v.find('Un problème est survenu|Pas de connexion'), 'message d\'erreur affiché'
        # Un vrai trajet donne moins de 40 % avec ce vert clair (contours) : la ligne de secours, 60 %.
        assert share > 0.5, f'aucune ligne droite ({share:.0%} de la hauteur)'
        return f'{detail}, ligne sur {share:.0%} de la hauteur'
    finally:
        v.sh(f'iptables -D {rule}; ip6tables -D {rule}')


def c1():
    order()
    v.wait('Nouvelle commande', 30)
    c.kill()
    v.tap('Voir la commande')
    v.tap('^Refuser$', 30)
    v.wait('Refuser la commande', 20)
    v.tap('Produit en rupture', 20)
    before = c.note_keys('refus|honorer')
    v.tap('^Refuser la commande$', 20)
    s = c.wait_new_note('refus|honorer', before, time.time())
    c.launch()
    c.wait('Accueil', 60)
    return within(s, 15, 'notification app fermée')


def c2():
    order()
    v.wait('Nouvelle commande', 30)
    if v.find('Plus tard'):
        v.tap('Plus tard')
    home(v, r'^Commandes')
    c.tap('Suivre ma commande')
    c.scroll_to('Annuler la commande')
    c.tap('Annuler la commande')
    c.wait('Garder la commande', 20)
    c.tap('^Annuler la commande$')
    c.wait('Tu as annulé', 30)
    t0 = time.time()
    while time.time() - t0 < 60:
        if not v.find('Réponds avant'):
            return within(round(time.time() - t0, 1), 20, 'vendeuse')
        time.sleep(1)
    raise AssertionError('la commande annulée reste à traiter chez la vendeuse')


def c3():
    v.kill()
    before = v.note_keys('Nouvelle commande')
    order()
    s = v.wait_new_note('Nouvelle commande', before, seen['t0'])
    v.d.open_notification()
    time.sleep(2)
    v.shot('notification')
    v.tap('Nouvelle commande', 20)
    v.wait('^Accepter$|Voir la commande', 60)
    return within(s, 15, 'notification app fermée')


def c7():
    """Vendeuse sans réseau plus de 60 s, app fermée : l'alerte l'attend."""
    v.kill()
    before = v.note_keys('Nouvelle commande')
    v.sh('svc wifi disable; svc data disable')
    try:
        time.sleep(3)
        order()
        time.sleep(90)
        assert not v.note_keys('Nouvelle commande') - before, 'le réseau de la vendeuse n\'était pas coupé'
    finally:
        v.sh('svc wifi enable; svc data enable')
    s = v.wait_new_note('Nouvelle commande', before, time.time(), 120)
    return within(s, 120, 'alerte après le retour du réseau')


def c4():
    if v.find('Voir la commande'):
        v.tap('Voir la commande')
    v.tap('^Accepter$', 30)
    home(c, r'^Moi')
    c.scroll_to('Mes commandes')
    c.tap('Mes commandes')
    # 1 950 F la nuit (livraison +20 %), 1 850 F le jour.
    c.tap(r'^Essai livraison / Le [^/]+ / 1.[89]50', 30)
    c.wait('^Livrée', 30)
    c.scroll_to('Signaler un problème')
    c.tap('Signaler un problème')
    c.tap('Article abîmé', 20)
    c.type(0, 'Produit abime a la livraison')
    c.sh('input keyevent 111')
    time.sleep(1)
    c.tap('Envoyer le signalement')
    c.tap('Voir le signalement', 30)
    c.wait('En cours de traitement', 30)
    a.reload()
    a.menu('Litiges')
    a.tap('Essai livraison', 60)
    # Le premier litige de la liste s'ouvre d'abord : ne jamais trancher celui d'une autre commande.
    a.wait('^Commande .* Essai livraison .*[89]50', 30)
    a.shot('litige')
    a.tap('Clore sans suite', 30)
    a.tap('Trancher le litige')
    time.sleep(3)
    a.shot('litige_tranche')
    return within(c.wait('Signalement clos sans remboursement', 90), 60, 'décision chez la cliente')


step('0', 'Quatre connexions', sign_in)
step('A1', 'Commande cash passée', a1)
step('A2', 'Alerte chez la vendeuse', a2)
step('A3', 'Commande visible dans l\'admin', a3)
step('A4', 'Acceptation vue par la cliente', a4)
step('A5', 'Course proposée et acceptée', a5)
step('A6', 'Le livreur est nommé', a6)
step('A7', 'Préparation puis prête', a7)
step('B4', 'Cartes du livreur et de la vendeuse', b4)
step('B5', '« Itinéraire » ouvre une carte', b5)
step('A8', 'Remise au livreur par code', a8)
step('B2', 'Carte du suivi et itinéraire', b2)
step('B3', 'Le livreur bouge sur la carte', b3)
step('B8', 'Le livreur avance, app de cartes ouverte', b8)
step('B6', 'Lien de suivi public', b6)
step('B9', 'Carte intacte au retour dans l\'app', b9)
step('C5', 'Réseau coupé puis rétabli', c5)
step('C6', 'Messages dans les deux sens', c6)
step('B7', 'Itinéraire indisponible', b7)
step('A9', 'Code de remise : faux puis juste', a9)
step('A10', 'Montants concordants', a10)
step('B1', 'Carte des boutiques', b1)
step('C1', 'Refus, app cliente fermée', c1)
step('C2', 'Annulation par la cliente', c2)
step('C3', 'Commande, app vendeuse fermée', c3)
step('C4', 'Signalement tranché par l\'admin', c4)
step('C7', 'Alerte gardée pour une vendeuse sans réseau', c7)
finish()
