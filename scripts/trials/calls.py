"""Essai réel des appels (spec 118) : la cliente (5554) appelle la vendeuse (5556).

Chaque critère est écrit avant l'essai et rendu « réussi » ou « échoué » ; une étape ratée
n'arrête pas les suivantes. Les captures vont dans `essai/`. Comptes d'essai du staging,
lus dans E2E_CALLS (jamais affichés).
"""
import os
import re
import subprocess
import sys
import time
import traceback

import uiautomator2 as u2

OUT = 'essai'
os.makedirs(OUT, exist_ok=True)
ACCOUNT = dict(l.split('=', 1) for l in os.environ['E2E_CALLS'].split() if '=' in l)
for _value in ACCOUNT.values():
    print(f'::add-mask::{_value}')
PKG = {'client': os.environ.get('PKG_CLIENT', 'africa.dym.dym_client'), 'vendor': os.environ.get('PKG_VENDOR', 'africa.dym.dym_vendor')}
SERIAL = {'client': 'emulator-5554', 'vendor': 'emulator-5556'}
RESULTS = []


class Phone:
    def __init__(self, who):
        self.who, self.pkg, self.serial = who, PKG[who], SERIAL[who]
        self.adb('install', '-r', f'dym_{who}.apk')
        for p in ('RECORD_AUDIO', 'CAMERA', 'POST_NOTIFICATIONS', 'BLUETOOTH_CONNECT'):
            self.sh(f'pm grant {self.pkg} android.permission.{p}')
        self.sh('settings put system screen_off_timeout 1800000')
        self.sh('settings put global window_animation_scale 0')
        self.sh('settings put global transition_animation_scale 0')
        self.sh('settings put system system_locales fr-FR')
        self.d = u2.connect(self.serial)
        self.d.settings['wait_timeout'] = 5

    def adb(self, *a):
        r = subprocess.run(['adb', '-s', self.serial, *a], capture_output=True, text=True, timeout=300)
        return r.stdout + r.stderr

    def sh(self, c):
        return self.adb('shell', c)

    def nodes(self):
        out = []
        for m in re.finditer(r'<node ([^>]*?)/?>', self.d.dump_hierarchy()):
            a = dict(re.findall(r'([\w-]+)="([^"]*)"', m.group(1)))
            t = ' | '.join(x for x in (a.get('text'), a.get('content-desc'), a.get('hint')) if x)
            b = [int(x) for x in re.findall(r'\d+', a.get('bounds', ''))]
            if len(b) == 4:
                out.append((t.replace('&#10;', ' / ').replace('&#39;', "'"), a.get('class', ''), b))
        return out

    def find(self, rx):
        return next((n for n in self.nodes() if re.search(rx, n[0])), None)

    def wait(self, rx, secs=25):
        t0 = time.time()
        while time.time() - t0 < secs:
            if self.find(rx):
                return round(time.time() - t0, 1)
            time.sleep(0.4)
        raise AssertionError(f'{self.who} : « {rx} » absent après {secs} s')

    def tap(self, rx, secs=25):
        self.wait(rx, secs)
        b = self.find(rx)[2]
        self.d.click((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)

    def type(self, index, value):
        f = [n for n in self.nodes() if 'EditText' in n[1]][index][2]
        self.d.click((f[0] + f[2]) // 2, (f[1] + f[3]) // 2)
        time.sleep(1)
        self.sh(f"input text '{value}'")
        time.sleep(1)

    def shot(self, name):
        try:
            self.d.screenshot(f'{OUT}/{name}_{self.who}.png')
            with open(f'{OUT}/{name}_{self.who}.txt', 'w') as f:
                f.write('\n'.join(f'{t} [{c}] {b}' for t, c, b in self.nodes() if t))
        except Exception as e:  # la capture ne doit jamais faire échouer l'essai
            print('capture', name, e)

    def launch(self):
        self.sh(f'monkey -p {self.pkg} -c android.intent.category.LAUNCHER 1')

    def alive(self):
        return bool(self.sh(f'pidof {self.pkg}').strip())

    def kill(self):
        """App fermée par Android (et non « arrêt forcé », qui bloque les notifications)."""
        self.sh('input keyevent HOME')
        time.sleep(3)
        self.sh(f'am kill {self.pkg}')
        time.sleep(2)

    def notes(self):
        return self.sh('dumpsys notification --noredact')

    def wait_note(self, rx, secs=30):
        t0 = time.time()
        while time.time() - t0 < secs:
            if any(self.pkg in b and re.search(rx, b) for b in self.notes().split('NotificationRecord(')):
                return round(time.time() - t0, 1)
            time.sleep(0.5)
        raise AssertionError(f'{self.who} : pas de notification « {rx} » en {secs} s')

    def wait_no_note(self, rx, secs=20):
        t0 = time.time()
        while time.time() - t0 < secs:
            if not any(self.pkg in b and re.search(rx, b) for b in self.notes().split('NotificationRecord(')):
                return round(time.time() - t0, 1)
            time.sleep(0.5)
        raise AssertionError(f'{self.who} : la notification « {rx} » reste')

    def login(self):
        self.launch()
        self.tap('Continuer avec mon email', 90)
        time.sleep(2)
        if not self.find('Mot de passe$') and self.find('mot de passe'):
            self.tap('mot de passe')
        up = self.who.upper()
        self.type(0, ACCOUNT[f'{up}_EMAIL'])
        self.type(1, ACCOUNT[f'{up}_PASSWORD'])
        self.d.press('back')
        time.sleep(1)
        button = [n for n in self.nodes() if n[0] == 'Se connecter'][-1][2]
        self.d.click((button[0] + button[2]) // 2, (button[1] + button[3]) // 2)
        time.sleep(15)


def step(number, title, fn):
    t0 = time.time()
    try:
        detail, ok = fn() or '', True
    except Exception as e:
        detail, ok = f'{type(e).__name__} : {e}', False
        traceback.print_exc()
    RESULTS.append((number, title, ok, detail))
    print(f'{"RÉUSSI" if ok else "ÉCHOUÉ"} [{number}] {title} ({time.time() - t0:.0f} s) {detail}', flush=True)
    for p in (client, vendor):
        p.shot(f'{len(RESULTS):02d}_{"ok" if ok else "ko"}_{number}')
    return ok


client, vendor = Phone('client'), Phone('vendor')
RING = "t'appelle|Appel entrant|Décrocher"


def back_to_chat():
    """Ramène la cliente dans la conversation et la vendeuse hors d'un appel."""
    for p in (client, vendor):
        for rx in ('^Raccrocher', '^Fermer'):
            if p.find(rx):
                p.tap(rx)
                time.sleep(2)
    if not client.find('^Appeler'):
        client.sh(f'am force-stop {client.pkg}')
        client.launch()
        time.sleep(8)
        client.tap('Messages|Boîte de réception|[Nn]otifications', 40)
        time.sleep(3)
        if client.find('^Messages'):
            client.tap('^Messages')
            time.sleep(2)
        client.tap('Essai appels', 40)
        client.wait('^Appeler', 30)


def ring(kind='^Appeler'):
    client.tap(kind)
    return client.wait('Ça sonne', 25)


def prepare(kill=True):
    back_to_chat()
    if kill:
        vendor.kill()
        assert not vendor.alive(), "l'app vendeuse tourne encore"


def talking():
    client.wait(r'En communication|\d\d:\d\d', 40)
    vendor.wait(r'En communication|\d\d:\d\d', 40)


def s_login():
    client.login()
    vendor.login()
    back_to_chat()


def s_ring_killed():
    prepare()
    t0 = time.time()
    client.tap('^Appeler')
    vendor.wait_note(RING, 30)
    return f"notification {time.time() - t0:.1f} s après l'appui, app fermée"


def s_caller_name():
    vendor.wait_note("Awa", 5)


def s_answer():
    vendor.sh('cmd statusbar expand-notifications')
    time.sleep(1)
    vendor.shot('notification')
    vendor.tap('^Décrocher', 15)
    talking()


def s_background():
    client.sh('input keyevent HOME')
    vendor.sh('input keyevent HOME')
    time.sleep(12)
    client.wait_note('En communication|appel', 5)
    vendor.wait_note('En communication|appel', 5)
    vendor.shot('hors_app')
    client.launch()
    talking()


def s_hang_up():
    client.tap('^Raccrocher')
    vendor.launch()
    vendor.wait_no_note('Raccrocher|En communication', 20)
    time.sleep(2)
    assert not vendor.find('En communication'), "la vendeuse est restée dans l'appel"


def s_decline():
    prepare()
    ring()
    vendor.wait_note(RING, 30)
    vendor.sh('cmd statusbar expand-notifications')
    time.sleep(1)
    vendor.tap('^Refuser', 15)
    client.wait('Appel refusé', 20)
    vendor.wait_no_note(RING, 10)


def s_cancel():
    prepare()
    ring()
    vendor.wait_note(RING, 30)
    client.tap('^Raccrocher')
    return f'{vendor.wait_no_note(RING, 20)} s pour se taire'


def s_locked():
    prepare()
    vendor.sh('input keyevent SLEEP')
    time.sleep(3)
    ring()
    vendor.wait_note(RING, 30)
    time.sleep(3)
    awake = 'mWakefulness=Awake' in vendor.sh('dumpsys power')
    vendor.shot('verrouille')
    client.tap('^Raccrocher')
    vendor.sh('input keyevent WAKEUP')
    vendor.sh('wm dismiss-keyguard')
    assert awake, "l'écran éteint ne s'est pas allumé"


def s_video():
    prepare()
    ring('^Appel vidéo')
    vendor.wait_note(RING, 30)
    vendor.sh('cmd statusbar expand-notifications')
    time.sleep(1)
    vendor.tap('^Décrocher', 15)
    vendor.wait('Raccrocher', 40)
    client.wait('Tourner', 40)
    time.sleep(12)
    for p in (client, vendor):
        p.shot('video')


def s_video_controls():
    client.tap('^Tourner')
    time.sleep(4)
    client.shot('video_tournee')
    client.tap('^Caméra')
    client.wait('Caméra coupée', 10)
    time.sleep(3)
    vendor.shot('video_coupee')
    client.tap('^Micro ouvert')
    client.wait('Micro coupé', 10)


def s_peer_dies():
    vendor.sh(f'am force-stop {vendor.pkg}')
    return f"{client.wait('Appel terminé|^Appeler', 60)} s pour finir côté cliente"


def s_missed():
    # L'arrêt forcé bloque les notifications : l'app doit être rouverte d'abord.
    vendor.launch()
    time.sleep(12)
    prepare()
    ring()
    vendor.wait_note(RING, 30)
    client.wait('Appel manqué|Appel terminé|^Appeler', 100)
    vendor.wait_no_note(RING, 20)
    return f"« Appel manqué » {vendor.wait_note('manqué', 30)} s après"


def s_next_call():
    prepare()
    ring()
    vendor.wait_note(RING, 30)


step('0', 'Connexion des deux comptes et conversation ouverte', s_login)
step('1', "La notification part dès l'appel, app fermée", s_ring_killed)
step('2', 'Le nom de la personne qui appelle est affiché', s_caller_name)
step('3', "« Décrocher » ouvre l'appel et le prend", s_answer)
step('7', "L'appel continue hors de l'app, avec une notification", s_background)
step('5a', "Raccrocher termine l'appel des deux côtés", s_hang_up)
step('4', '« Refuser » fonctionne app fermée', s_decline)
step('5b', "La sonnerie s'arrête quand la cliente raccroche", s_cancel)
step('3b', "Téléphone verrouillé : l'écran s'allume", s_locked)
step('8a', 'Vidéo : les deux images', s_video)
step('8b', 'Vidéo : tourner, couper la caméra et le micro', s_video_controls)
step('10', "L'autre app est tuée : l'appel se termine", s_peer_dies)
step('11', 'Personne ne répond : « Appel manqué »', s_missed)
step('6', "Un appel resté ouvert ne bloque pas le suivant", s_next_call)

for p in (client, vendor):
    with open(f'{OUT}/logcat_{p.who}.txt', 'w') as f:
        f.write('\n'.join(l for l in p.adb('logcat', '-d').splitlines()
                          if re.search(r'flutter|AndroidRuntime|livekit|FCM|Firebase', l))[-400000:])
with open(f'{OUT}/rapport.md', 'w') as f:
    f.write('| Critère | Résultat | Détail |\n|---|---|---|\n')
    f.writelines(f'| {n} {t} | {"réussi" if ok else "échoué"} | {d} |\n' for n, t, ok, d in RESULTS)
print(open(f'{OUT}/rapport.md').read())
sys.exit(0 if all(r[2] for r in RESULTS) else 1)
