"""Téléphone Android piloté pour les essais réels : adb et lecture de l'écran."""
import os
import re
import subprocess
import time
import traceback

import uiautomator2 as u2

OUT = 'essai'
os.makedirs(OUT, exist_ok=True)
ACCOUNT = dict(l.split('=', 1) for l in (os.environ.get('E2E_FOUR') or os.environ.get('E2E_CALLS', '')).split() if '=' in l)
# Les comptes permanents, même quand un essai en crée un neuf à leur place.
SECRET = dict(ACCOUNT)
for _value in ACCOUNT.values():
    print(f'::add-mask::{_value}')
PKG = {w: f'africa.dym.dym_{w}' for w in ('client', 'vendor', 'delivery')}
# Ports des émulateurs : EMU_PORT est le premier (5554 par défaut).
_port = int(os.environ.get('EMU_PORT', 5554))
SERIAL = {w: f'emulator-{_port + 2 * i}' for i, w in enumerate(PKG)}
RESULTS = []


def hide(text):
    """Aucun identifiant d'essai dans les fichiers rendus."""
    for value in (*ACCOUNT.values(), *SECRET.values()):
        text = text.replace(value, '***')
    return text


class Phone:
    def __init__(self, who):
        self.who, self.pkg, self.serial = who, PKG[who], SERIAL[who]
        self.adb('install', '-r', f'dym_{who}.apk')
        for p in ('RECORD_AUDIO', 'CAMERA', 'POST_NOTIFICATIONS', 'BLUETOOTH_CONNECT'):
            self.sh(f'pm grant {self.pkg} android.permission.{p}')
        self.sh('settings put system screen_off_timeout 1800000')
        self.sh('settings put global window_animation_scale 0')
        self.sh('settings put global transition_animation_scale 0')
        # Les libellés cherchés sont en français.
        self.sh(f'cmd locale set-app-locales {self.pkg} --locales fr-FR')
        self.d = u2.connect(self.serial)
        self.d.settings['wait_timeout'] = 5

    def adb(self, *a):
        r = subprocess.run(['adb', '-s', self.serial, *a], capture_output=True, text=True, timeout=300,
                           encoding='utf-8', errors='replace')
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
        # Un volet qui se déplie bouge encore : on touche quand il est posé.
        b = self.find(rx)[2]
        for _ in range(8):
            time.sleep(0.4)
            now = self.find(rx)
            if now and now[2] == b:
                break
            b = now[2] if now else b
        self.d.click((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)

    def type(self, index, value):
        f = [n for n in self.nodes() if 'EditText' in n[1]][index][2]
        # Certains champs sont annoncés plus hauts qu'ils ne sont : on touche le haut.
        self.d.click((f[0] + f[2]) // 2, f[1] + min((f[3] - f[1]) // 2, 48))
        time.sleep(1)
        # Le champ porte parfois son aide au-dessus de lui, et un bouton dessous : le milieu, puis le bas.
        for y in ((f[1] + f[3]) // 2, f[3] - 40):
            if 'mInputShown=true' in self.sh('dumpsys input_method'):
                break
            self.d.click((f[0] + f[2]) // 2, y)
            time.sleep(1)
        self.sh(f"input text '{value}'")
        time.sleep(1)

    def text(self):
        return ' ¦ '.join(t for t, _, _ in self.nodes() if t)

    def scroll_to(self, rx, tries=12, up=False):
        """Fait défiler la page jusqu'au texte ; rend ses limites à l'écran."""
        w, h = self.d.window_size()
        # Une page garde sa position : ce qu'on cherche peut être plus haut.
        for turn in range(2 * tries):
            n = self.find(rx)
            if n and n[2][1] < h * 0.86 and n[2][3] > h * 0.1:
                return n[2]
            y = (0.35, 0.7) if up == (turn < tries) else (0.7, 0.35)
            self.d.swipe(w * 0.04, h * y[0], w * 0.04, h * y[1], 0.3)
            time.sleep(1.2)
        n = self.find(rx)
        if n:
            return n[2]
        raise AssertionError(f'{self.who} : « {rx} » introuvable en défilant')

    def gps(self, lat, lng):
        self.adb('emu', 'geo', 'fix', str(lng), str(lat))

    def shot(self, name):
        try:
            self.d.screenshot(f'{OUT}/{name}_{self.who}.png')
            with open(f'{OUT}/{name}_{self.who}.txt', 'w') as f:
                f.write(hide('\n'.join(f'{t} [{c}] {b}' for t, c, b in self.nodes() if t)))
        except Exception as e:  # la capture ne doit jamais faire échouer l'essai
            print('capture', name, e)

    def fresh(self):
        """App comme au premier lancement, en français."""
        self.sh(f'pm clear {self.pkg}')
        self.sh(f'cmd locale set-app-locales {self.pkg} --locales fr-FR')

    def frozen(self):
        """Blocages (ANR) et plantages de notre app, lus dans le journal."""
        log = self.adb('logcat', '-d')
        return re.findall(rf'ANR in {re.escape(self.pkg)}|Process: {re.escape(self.pkg)}, PID', log)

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

    def note_keys(self, rx):
        """Notifications de l'app qui correspondent, avec leur heure : une relance compte comme nouvelle."""
        return {(b[:60], tuple(re.findall(r'(?:mUpdateTimeMs|when|mCreationTimeMs)=(\d+)', b)))
                for b in self.notes().split('NotificationRecord(') if self.pkg in b and re.search(rx, b)}

    def wait_new_note(self, rx, before, since, secs=40):
        """Secondes entre [since] et une notification absente de [before]."""
        while time.time() - since < secs:
            if self.note_keys(rx) - before:
                return round(time.time() - since, 1)
            time.sleep(0.5)
        raise AssertionError(f'{self.who} : pas de nouvelle notification « {rx} » en {secs} s')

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
        if self.find('Déjà un compte'):
            self.tap('Déjà un compte')
            time.sleep(2)
        up = self.who.upper()
        self.type(0, ACCOUNT[f'{up}_EMAIL'])
        self.type(1, ACCOUNT[f'{up}_PASSWORD'])
        self.d.press('back')
        time.sleep(1)
        button = [n for n in self.nodes() if n[0] == 'Se connecter'][-1][2]
        self.d.click((button[0] + button[2]) // 2, (button[1] + button[3]) // 2)
        time.sleep(15)


def report():
    """Écrit le rapport critère par critère ; rend 0 si tout est réussi."""
    lines = ['| Critère | Résultat | Détail |', '|---|---|---|']
    lines += [f'| {n} {t} | {"réussi" if ok else "échoué"} | {d} |' for n, t, ok, d in RESULTS]
    with open(f'{OUT}/rapport.md', 'w') as f:
        f.write('\n'.join(lines))
    print('\n'.join(lines))
    return 0 if all(r[2] for r in RESULTS) else 1


# Critères à rejouer (« L3,L7 ») ; vide : tous. Une correction ne fait rejouer que ce qu'elle touche.
ONLY = {n for n in os.environ.get('ONLY', '').split(',') if n}


def run_step(phones, number, title, fn, always=False):
    """Joue un critère sans arrêter les suivants et photographie les téléphones."""
    if ONLY and number not in ONLY and not always:
        return True
    t0 = time.time()
    try:
        detail, ok = fn() or '', True
    except Exception as e:
        detail, ok = f'{type(e).__name__} : {e}', False
        traceback.print_exc()
    RESULTS.append((number, title, ok, detail))
    print(f'{"RÉUSSI" if ok else "ÉCHOUÉ"} [{number}] {title} ({time.time() - t0:.0f} s) {detail}', flush=True)
    for p in phones:
        p.shot(f'{len(RESULTS):02d}_{"ok" if ok else "ko"}_{number}')
    return ok


def save_logs(phones):
    for p in phones:
        with open(f'{OUT}/logcat_{p.who}.txt', 'w') as f:
            f.write(hide('\n'.join(l for l in p.adb('logcat', '-d').splitlines()
                              if re.search(r'flutter|AndroidRuntime|livekit|FCM|Firebase|dym|Watchdog|lowmemorykiller|lmkd|DEBUG', l))[-400000:]))
        # Pile de chaque fil au moment d'un blocage, et raison d'un redémarrage d'Android.
        with open(f'{OUT}/blocages_{p.who}.txt', 'w') as f:
            for tag in ('data_app_anr', 'data_app_crash', 'data_app_native_crash', 'system_server_watchdog', 'system_server_crash',
                        'SYSTEM_TOMBSTONE'):
                f.write(hide(f'##### {tag}\n' + p.adb('shell', 'dumpsys', 'dropbox', '--print', tag)[:300000] + '\n'))
