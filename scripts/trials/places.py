"""Essai réel de « On livre où ? » (spec 117), en visite sans compte, contre le staging.

Critères écrits avant l'essai ; la position du téléphone est simulée par l'émulateur.
"""
import sys
import threading
import time

from phone import Phone, report, run_step, save_logs

phone = Phone('client')
POINT = [6.153, 1.219]
FINE = 'android.permission.ACCESS_FINE_LOCATION'
COARSE = 'android.permission.ACCESS_COARSE_LOCATION'


def feed():
    """L'émulateur oublie vite sa position : elle est répétée."""
    while True:
        phone.adb('emu', 'geo', 'fix', str(POINT[1]), str(POINT[0]))
        time.sleep(2)


threading.Thread(target=feed, daemon=True).start()


def step(number, title, fn):
    return run_step((phone,), number, title, fn)


def question(lat, lng, granted=True):
    """Premier lancement jusqu'à « On livre où ? »."""
    POINT[:] = [lat, lng]
    phone.fresh()
    if granted:
        phone.sh(f'pm grant {phone.pkg} {FINE}')
        phone.sh(f'pm grant {phone.pkg} {COARSE}')
    # Laisse le téléphone oublier la ville précédente.
    time.sleep(20)
    phone.launch()
    phone.tap('Découvrir sans compte', 90)
    phone.wait('On livre où', 20)


def by_position(lat, lng):
    question(lat, lng)
    phone.tap('^Utiliser ma position')


def s_no_list():
    question(6.153, 1.219, granted=False)
    for rx in ('Togo', "Côte d'Ivoire", 'France'):
        assert not phone.find(rx), f'liste de pays encore là : {rx}'
    assert not phone.find('autoriser|Autoriser|[Aa]llow'), 'position demandée sans geste'


def s_refused():
    phone.tap('^Utiliser ma position')
    phone.tap("^Don.t allow$|^Ne pas autoriser$", 20)
    phone.wait("pas autorisé la position", 20)


def s_gps_off():
    question(6.153, 1.219)
    phone.sh('cmd location set-location-enabled false')
    try:
        phone.tap('^Utiliser ma position')
        time.sleep(4)
        if phone.find('No thanks|Non merci'):
            phone.tap('No thanks|Non merci')
        phone.wait('position de ton téléphone est éteinte', 25)
    finally:
        phone.sh('cmd location set-location-enabled true')
        time.sleep(5)


def city(lat, lng, name):
    def go():
        by_position(lat, lng)
        secs = phone.wait(f'Livraison à .*{name}', 60)
        time.sleep(6)
        assert not phone.find('Aucune boutique ne livre'), 'aucune boutique'
        return f'accueil en {secs} s'
    return go


def s_kept():
    phone.sh(f'am force-stop {phone.pkg}')
    phone.launch()
    phone.wait('Livraison à .*Paris', 60)


def s_no_store():
    by_position(45.758, 4.832)
    phone.wait('Livraison à .*Lyon', 60)
    phone.wait('Aucune boutique ne livre ici', 30)
    phone.wait('Les plus proches', 10)
    phone.wait('Changer de lieu', 5)


def s_map():
    phone.tap('Livraison à')
    phone.wait('On livre où', 15)
    phone.tap('^Choisir sur la carte')
    time.sleep(8)
    phone.type(0, 'agoe')
    phone.tap('Agoè', 20)
    phone.wait('Agoè, Lomé', 25)
    phone.wait('boutiques? livre', 15)
    phone.shot('carte')
    phone.tap('^Livrer ici')
    phone.wait('Livraison à Agoè', 40)
    phone.wait('Boutiques près de toi', 20)
    assert not phone.find('Aucune boutique ne livre'), "boutiques de l'ancien lieu"


def s_far():
    by_position(6.37, 2.39)
    time.sleep(12)
    phone.wait('Livraison à|pas encore', 40)
    assert not phone.find('Boutiques près de toi'), 'boutiques à 130 km présentées comme proches'


step('1', 'Aucune liste de pays, position non demandée sans geste', s_no_list)
step('6a', 'Position refusée : message juste', s_refused)
step('6b', 'GPS coupé : message juste', s_gps_off)
step('4a', 'Lomé : boutiques affichées', city(6.153, 1.219, 'Lomé'))
step('4b', 'Abidjan : boutiques affichées', city(5.348, -4.008, 'Abidjan'))
step('4c', 'Paris : boutiques affichées', city(48.857, 2.352, 'Paris'))
step('2', 'Le lieu est gardé après redémarrage', s_kept)
step('5', 'Lyon : aucune boutique, les plus proches, changer de lieu', s_no_store)
step('7', 'Carte : chercher « agoe », choisir, livrer ici', s_map)
step('5b', 'Cotonou : aucune boutique du Togo présentée comme livrant', s_far)
save_logs((phone,))
sys.exit(report())
