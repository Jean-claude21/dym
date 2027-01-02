"""Vendeuse neuve (spec 122) : V1 inscription et ouverture, V9 seconde boutique, V13 achat de gros rejoint."""
import secrets
import sys
import time

import orders
import phone as trial
import signup
from hands import Hands
from partner import Partner
from phone import report, run_step, save_logs

HERE = {'p_latitude': 6.1530, 'p_longitude': 1.2190}
RUN = secrets.token_hex(2)
NAME = f'Essai neuf {RUN}'
v = Hands('vendor')
tag, email, password = signup.prepare('vendor')
# Les identifiants d'Akossiwa, lus avant que prepare() ne les remplace, viennent du secret.
akossiwa, client, admin = (Partner(trial.SECRET[f'{w}_EMAIL'], trial.SECRET[f'{w}_PASSWORD'])
                           for w in ('VENDOR', 'CLIENT', 'ADMIN'))
run = {}


def until(check, what, secs=25):
    end = time.time() + secs
    while time.time() < end:
        if value := check():
            return value
        time.sleep(1)
    raise AssertionError(f'serveur : {what}')


def v1_open():
    waited = signup.sign_up(v, tag, email, password, 'Essivi')
    v.wait('^Ta boutique', 60)
    v.shot('page_1')
    v.write(0, NAME)
    v.scroll_to('^Au marché')
    v.tap('^Au marché')
    v.scroll_to('^Légumes')
    v.tap('^Légumes')
    v.last('^Continuer$')
    v.wait('^Adresse et livraison', 25)
    v.shot('page_2')
    v.scroll_to('Adresse de ramassage', 90)
    v.write(next(i for i, n in enumerate(v.fields()) if 'Adresse de ramassage' in n[0]), 'Rue 12')
    v.scroll_to('Repère', 10)
    v.write(next(i for i, n in enumerate(v.fields()) if 'Repère' in n[0]), 'Portail vert')
    v.scroll_to('Tout sélectionner', 20)
    v.tap('Tout sélectionner')
    v.shot('page_2_remplie')
    v.last('^Continuer$')
    v.wait('^Paiement et horaires', 25)
    v.shot('page_3')
    v.scroll_to('(?i)^(cash|espèces)')
    v.tap('(?i)^(cash|espèces)')
    v.shot('page_3_remplie')
    v.last('^Ouvrir ma boutique$')
    v.wait('Ta boutique est ouverte|^Commandes', 40)
    v.shot('ouverte')
    me = run['me'] = Partner(email, password)
    store = run['store'] = me.rpc('my_store')['id']
    me.rpc('set_store_hours', p_hours=[{'weekday': d, 'opens_at': '00:00', 'closes_at': '23:59'} for d in range(1, 8)])
    until(lambda: store in str(client.rpc('discover_stores', p_limit=60, **HERE)), 'la cliente ne trouve pas la boutique')
    return f'code reçu en {waited} s'


def v13_join():
    akossiwa.rpc('set_wholesaler', p_on=True)
    offer = akossiwa.rpc('create_wholesale_offer', p_product=orders.PRODUCT, p_unit_price_minor=1000,
                         p_min_quantity=10, p_days=3, p_note=f'essai {RUN}')
    run['offer'] = offer['id']
    v.fresh_start()
    v.row('Boutique', '^Achats de gros')
    v.scroll_to('^Réserver')
    v.tap('^Réserver')
    time.sleep(2)
    v.write(0, 10)
    v.shot('reserver')
    v.last('^Réserver')
    mine = lambda: next(o for o in akossiwa.rpc('wholesale_board')['mine'] if o['id'] == run['offer'])
    until(lambda: mine()['committed'] == 10, "la grossiste ne voit pas l'engagement")


def v9_second():
    akossiwa.rpc('invite_store_staff', p_email=email, p_role='manager')
    v.fresh_start()
    v.row('Boutique', '^Changer de boutique')
    v.shot('boutiques')
    v.last('^Essai livraison')
    active = lambda: next(s['name'] for s in run['me'].rpc('my_stores') if s['active'])
    until(lambda: active() == 'Essai livraison', "l'autre boutique n'est pas active")
    v.tab('Boutique')
    v.wait('Essai livraison', 30)
    v.row('Boutique', '^Changer de boutique')
    v.last(f'^{NAME}')
    until(lambda: active() == NAME, 'retour impossible à la première boutique')


STEPS = (('V1', 'Inscription puis ouverture', v1_open), ('V13b', 'Achat de gros rejoint', v13_join),
         ('V9', 'Seconde boutique', v9_second))
try:
    v.sh('svc wifi enable; svc data enable')
    v.fresh()
    for permission in ('POST_NOTIFICATIONS', 'CAMERA'):
        v.sh(f'pm grant {v.pkg} android.permission.{permission}')
    admin.api(f'/v1/admin/stores/{orders.STORE}/status', status='active', reason='essai spec 122')
    akossiwa.rpc('set_store_open', p_open=True)
    for number, title, fn in STEPS:
        run_step((v,), number, title, fn)
finally:
    if run.get('offer'):
        akossiwa.rpc('decide_wholesale_offer', p_offer=run['offer'], p_confirm=False)
    akossiwa.rpc('remove_store_staff', p_email=email)
    for store in filter(None, (orders.STORE, run.get('store'))):
        admin.api(f'/v1/admin/stores/{store}/status', status='suspended', reason='fin essai spec 122')
    save_logs((v,))
slow = v.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
