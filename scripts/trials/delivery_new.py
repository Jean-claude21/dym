"""Livreur neuf (spec 122) : D1, inscription, mise en ligne, et une vraie course proposée."""
import sys
import time

import orders
import phone as trial
import signup
from hands import Hands
from partner import Partner
from phone import report, run_step, save_logs

d = Hands('delivery')
tag, email, password = signup.prepare('delivery')
client, vendor, admin = (Partner(trial.SECRET[f'{w}_EMAIL'], trial.SECRET[f'{w}_PASSWORD'])
                         for w in ('CLIENT', 'VENDOR', 'ADMIN'))
run = {}


def d1_join():
    waited = signup.sign_up(d, tag, email, password, 'Edem')
    d.wait('^Devenir livreur', 60)
    d.shot('devenir')
    d.write(next(i for i, n in enumerate(d.fields()) if 'Téléphone' in n[0]), '+22890000199')
    d.scroll_to('^Moto')
    d.tap('^Moto')
    if not d.find('^Tokoin'):
        d.scroll_to('^Tokoin$', 90)
    d.shot('zones')
    me = Partner(email, password)
    d.last('^Commencer à livrer$')
    d.wait('^Missions', 40)
    d.shot('missions')
    if d.find('^Hors ligne'):
        d.tap('^Hors ligne')
    time.sleep(3)
    assert me.rpc('my_courier_profile')['is_online'], 'le livreur reste hors ligne'
    run['order'] = orders.place(client)
    orders.advance(vendor, run['order'], orders.READY[0])
    end = time.time() + 30
    while not any(m['order_id'] == run['order'] for m in me.rpc('available_missions')):
        assert time.time() < end, "aucune course proposée au nouveau livreur"
        time.sleep(1)
    d.scroll_to('Essai livraison')
    return f'code reçu en {waited} s, course proposée'


try:
    d.sh('svc wifi enable; svc data enable')
    d.fresh()
    for permission in ('POST_NOTIFICATIONS', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION'):
        d.sh(f'pm grant {d.pkg} android.permission.{permission}')
    d.adb('emu', 'geo', 'fix', '1.2260', '6.1680')
    admin.api(f'/v1/admin/stores/{orders.STORE}/status', status='active', reason='essai spec 122')
    vendor.rpc('set_store_open', p_open=True)
    run_step((d,), 'D1', 'Inscription puis mise en ligne', d1_join)
finally:
    if run.get('order'):
        state = client.rpc('my_order', p_id=run['order'])['status']
        admin.api(f'/v1/admin/orders/{run["order"]}/cancel', expected=state, reason='fin essai spec 122')
    admin.api(f'/v1/admin/stores/{orders.STORE}/status', status='suspended', reason='fin essai spec 122')
    save_logs((d,))
slow = d.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
