"""Livreur (spec 122) : critères D2 à D10, écrits dans la spec avant l'essai.

Chaque geste est fait dans l'app livreur ; la cliente, la vendeuse et l'admin agissent par le vrai
serveur, et chaque montant y est relu. D10 : le QR affiché est lu sur la capture, puis remis au
serveur comme le fait l'app vendeuse ; sa caméra, elle, se vérifie sur un vrai téléphone.
"""
import re
import sys
import time
import urllib.parse
import urllib.request

import cv2

import orders
import partner
import phone as trial
from hands import Hands
from partner import Partner
from phone import report, run_step, save_logs

STORE, FUNCTIONS = orders.STORE, partner._CONFIG['DYM_FUNCTIONS_URL'].rstrip('/')
d = Hands('delivery')
me, client, vendor, admin = (Partner(trial.ACCOUNT[f'{w}_EMAIL'], trial.ACCOUNT[f'{w}_PASSWORD'])
                             for w in ('DELIVERY', 'CLIENT', 'VENDOR', 'ADMIN'))
run = {}


def until(check, what, secs=20):
    end = time.time() + secs
    while time.time() < end:
        if value := check():
            return value
        time.sleep(1)
    raise AssertionError(f'serveur : {what}')


def wallet(person):
    return person.rpc('my_wallet')['balance_minor']


def status():
    return client.rpc('my_order', p_id=run['order'])['status']


def shown(amount):
    """Le montant est écrit à l'écran, quels que soient les espaces."""
    return str(amount) in re.sub(r'[\s\u202f\u00a0]', '', d.text())


def proposed():
    return any(m['order_id'] == run['order'] for m in me.rpc('available_missions'))


def d2_offline():
    d.tab('Missions')
    if d.find('^En ligne'):
        d.tap('^En ligne')
    until(lambda: not me.rpc('my_courier_profile')['is_online'], 'le livreur reste en ligne')
    run['order'] = orders.place(client)
    orders.advance(vendor, run['order'], orders.READY[0])
    time.sleep(8)
    assert not d.find('Accepter la course'), 'une course est proposée hors ligne'
    assert not proposed(), 'le serveur propose une course hors ligne'
    d.shot('hors_ligne')
    d.tap('^Hors ligne')
    until(lambda: me.rpc('my_courier_profile')['is_online'], 'le livreur reste hors ligne')
    until(proposed, 'la course ne lui est pas proposée en ligne')
    # D'autres boutiques proposent aussi leurs courses : on prend celle de l'essai.
    for _ in range(12):
        card = next((n[2] for n in d.nodes() if 'Essai livraison' in n[0] and 'encaisser' in n[0]), None)
        # Le bouton est dans la carte : même bas, à quelques points près.
        below = [n[2] for n in d.nodes() if card and n[0] == 'Accepter la course' and card[1] < n[2][1] <= card[3]]
        if below and below[0][3] < d.d.window_size()[1] * 0.88:
            break
        w, h = d.d.window_size()
        d.d.swipe(w * 0.04, h * 0.7, w * 0.04, h * 0.45, 0.3)
        time.sleep(1.2)
    assert below, "la course de l'essai n'est pas à l'écran"
    d.click(min(below, key=lambda b: b[1]))
    until(lambda: any(m['order_id'] == run['order'] for m in me.rpc('my_missions')), 'course non prise')


def d10_qr():
    orders.advance(vendor, run['order'], *orders.READY[1:])
    d.scroll_to('Code de récupération', 40)
    d.tap('Code de récupération')
    d.wait('Montre ce code', 20)
    time.sleep(2)
    d.shot('qr')
    path = f'{trial.OUT}/qr_lu.png'
    d.d.screenshot(path)
    code, *_ = cv2.QRCodeDetector().detectAndDecode(cv2.imread(path))
    assert code, 'QR illisible sur la capture'
    answer = vendor.rpc('store_confirm_pickup', p_order=run['order'], p_code=code.removeprefix('dym-pickup:'))
    assert answer['ok'], 'code du QR refusé'
    until(lambda: status() == 'out_for_delivery', 'la commande ne part pas')
    d.d.press('back')


def d9_share():
    d.tab('Missions')
    d.scroll_to('Partager ma course')
    d.tap('Partager ma course')
    time.sleep(4)
    d.shot('partage')
    link = re.search(r'https?://[^\s¦|]+', urllib.parse.unquote(d.text()))
    # Copié sans être affiché : le serveur rend au livreur le lien que son app vient de créer.
    url = link[0] if link else f"{FUNCTIONS}/t/{me.rpc('share_tracking', p_order=run['order'])['token']}"
    for address, proof in ((url, 'DYM'), (f'{url}/data', 'out_for_delivery')):
        request = urllib.request.Request(address, headers={'user-agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(request, timeout=30) as page:
            assert proof in page.read().decode(), f'la page de la course ne montre pas « {proof} »'
    if not d.find('^Missions'):
        d.d.press('back')
    return 'lien affiché dans le partage' if link else 'lien copié'


def d5_unreachable():
    d.tab('Missions')
    d.scroll_to('Cliente injoignable')
    d.tap('Cliente injoignable')
    d.wait('La cliente est prévenue. Attends 10', 20)
    until(lambda: any(n['kind'] == 'courier_at_door' and n['order_id'] == run['order']
                      for n in client.rpc('my_notifications')), "la cliente n'est pas prévenue")


def d6_sos():
    d.tab('Missions')
    d.scroll_to('^SOS')
    d.tap('^SOS')
    d.tap("Envoyer l'alerte", 20)
    d.wait('Alerte envoyée', 20)
    mine = lambda: [i for i in admin.rpc('admin_delivery_incidents', p_open_only=True) if i['order_id'] == run['order']]
    until(lambda: any(i['kind'] == 'sos' for i in mine()), "l'admin ne voit pas le SOS")
    for incident in mine():
        admin.rpc('admin_resolve_incident', p_incident=incident['id'])


def d3_earnings():
    before = me.rpc('courier_earnings')
    answer = client.rpc('my_handover_code', p_order=run['order'])
    code = re.search(r'\b\d{4}\b', str(answer))[0]
    d.tab('Missions')
    d.scroll_to('^Commande remise')
    d.tap('^Commande remise')
    d.wait('Code de remise', 20)
    for digit in code:
        d.tap(f'^{digit}$')
    d.tap('Valider la remise')
    until(lambda: status() == 'delivered', 'commande non livrée')
    after = until(lambda: (e := me.rpc('courier_earnings'))['today_count'] > before['today_count'] and e, 'gain absent')
    d.tab('Gains')
    d.d.swipe(360, 500, 360, 1200, 0.3)
    time.sleep(4)
    d.shot('gains')
    assert shown(after['today_fees_minor']), f"{after['today_fees_minor']} absent de l'écran"
    d.tab('Historique')
    d.wait('Essai livraison', 20)
    return f"{after['today_count']} course(s), {after['today_fees_minor']} F"


def d4_cash():
    owed = lambda: sum(x['amount_minor'] for x in me.rpc('courier_earnings')['cash'] if x['store_id'] == STORE)
    due, mine = owed(), next(c for c in vendor.rpc('store_courier_cash') if c['courier_id'] == me.id)
    assert due > 0 and due == mine['amount_minor'], f'livreur {due}, vendeuse {mine["amount_minor"]}'
    d.tab('Gains')
    d.scroll_to('Cash à remettre')
    assert shown(due), f'{due} absent des gains'
    vendor.rpc('confirm_courier_cash', p_courier=me.id, p_key=str(orders.uuid.uuid4()))
    until(lambda: owed() == 0, 'le livreur doit encore ce cash')
    return f'{due} F remis'


def d7_topup():
    before, code = wallet(client), client.rpc('cash_topup_code')['code']
    d.tab('Gains')
    d.scroll_to('Point de recharge')
    d.tap('Point de recharge')
    d.wait('Créditer son wallet', 20)
    fields = {('montant' if 'Montant' in n[0] else 'code'): i for i, n in enumerate(d.fields())}
    d.write(fields['code'], code)
    d.scroll_to('Montant')
    d.write(next(i for i, n in enumerate(d.fields()) if 'Montant' in n[0]), 1000)
    d.shot('recharge')
    d.scroll_to('Créditer son wallet')
    d.last('Créditer son wallet')
    until(lambda: wallet(client) == before + 1000, f'solde cliente {wallet(client)}, attendu {before + 1000}')
    client.rpc('wallet_withdraw_simulated', p_amount_minor=1000, p_key=str(orders.uuid.uuid4()))


def d8_withdraw():
    # L'argent reçu d'un proche ne se retire pas : 100 F à lui, à retirer.
    me.rpc('wallet_topup_simulated', p_amount_minor=100, p_key=str(orders.uuid.uuid4()))
    before = wallet(me)
    d.tab('Gains')
    d.scroll_to('Retirer mes gains')
    d.tap('Retirer mes gains')
    time.sleep(2)
    d.write(0, 100, clear=True)
    d.shot('retrait')
    d.last('^(Retirer|Confirmer)')
    until(lambda: wallet(me) == before - 100, f'solde {wallet(me)}, attendu {before - 100}')


STEPS = (('D2', 'Hors ligne puis en ligne', d2_offline), ('D10', 'QR de récupération', d10_qr),
         ('D9', 'Partager ma course', d9_share), ('D5', 'Cliente injoignable', d5_unreachable), ('D6', 'SOS', d6_sos),
         ('D3', 'Historique et gains', d3_earnings), ('D4', 'Cash à remettre', d4_cash),
         ('D7', 'Recharger un wallet', d7_topup), ('D8', 'Retrait', d8_withdraw))
try:
    d.sh('svc wifi enable; svc data enable')
    d.fresh()
    for permission in ('POST_NOTIFICATIONS', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'CAMERA'):
        d.sh(f'pm grant {d.pkg} android.permission.{permission}')
    d.adb('emu', 'geo', 'fix', '1.2260', '6.1680')
    admin.api(f'/v1/admin/stores/{STORE}/status', status='active', reason='essai spec 122')
    vendor.rpc('set_store_open', p_open=True)
    me.rpc('set_courier_online', p_online=True)
    for left in me.rpc('my_missions'):
        if left['status'] in ('accepted', 'preparing', 'ready'):
            me.rpc('release_mission', p_order=left['order_id'])
    d.login()
    d.wait('^Missions', 40)
    for number, title, fn in STEPS:
        run_step((d,), number, title, fn)
finally:
    # Ni commande ouverte ni boutique d'essai visible après l'essai.
    if run.get('order') and status() not in ('delivered', 'cancelled', 'refused'):
        admin.api(f'/v1/admin/orders/{run["order"]}/cancel', expected=status(), reason='fin essai spec 122')
    admin.api(f'/v1/admin/stores/{STORE}/status', status='suspended', reason='fin essai spec 122')
    save_logs((d,))
slow = d.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
