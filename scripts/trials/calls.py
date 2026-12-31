"""Essai réel des appels (spec 118) : la cliente (5554) appelle la vendeuse (5556).

Chaque critère est écrit avant l'essai et rendu « réussi » ou « échoué » ; une étape ratée
n'arrête pas les suivantes. Les captures vont dans `essai/`. Comptes d'essai du staging,
lus dans E2E_CALLS (jamais affichés).
"""
import sys
import time

from phone import Phone, report, run_step, save_logs


def step(number, title, fn):
    return run_step((client, vendor), number, title, fn)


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


def sound_ok():
    for p in (client, vendor):
        assert not p.find('Son indisponible'), f'{p.who} : son indisponible'


def sees_peer(p, name):
    """En vidéo, le nom monte en haut de l'écran ; sans image, il reste au milieu."""
    top = p.find(name)[2][1]
    assert top < 600, f"{p.who} : pas d'image de l'autre personne"


def s_answer():
    vendor.sh('cmd statusbar expand-notifications')
    time.sleep(1)
    vendor.shot('notification')
    vendor.tap('^Décrocher', 15)
    talking()
    time.sleep(20)
    sound_ok()


def s_background():
    client.sh('input keyevent HOME')
    vendor.sh('input keyevent HOME')
    time.sleep(12)
    client.wait_note('En communication|appel', 5)
    vendor.wait_note('En communication|appel', 5)
    vendor.shot('hors_app')
    client.launch()
    vendor.launch()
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
    sees_peer(client, 'Essai appels')
    sees_peer(vendor, 'Awa')
    sound_ok()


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

save_logs((client, vendor))
sys.exit(report())
