"""Vendeuse (spec 122) : V6, vente dictée. La phrase est entendue par le micro du téléphone simulé."""
import sys
import time

import mic
import orders
import phone as trial
from hands import Hands
from partner import Partner
from phone import report, run_step, save_logs

v = Hands('vendor')
owner, client, admin = (Partner(trial.ACCOUNT[f'{w}_EMAIL'], trial.ACCOUNT[f'{w}_PASSWORD'])
                        for w in ('VENDOR', 'CLIENT', 'ADMIN'))


def stock():
    return client.rpc('product_page', p_product=orders.PRODUCT)['variants'][0]['stock_quantity']


def v6_dictated():
    before, sales = stock(), len(owner.rpc('my_till')['sales'])
    v.row('Boutique', '^Mon argent')
    v.tap('Vente cash', 20)
    v.tap('^Dicter la vente', 20)
    time.sleep(2)
    mic.say('vente')
    time.sleep(1)
    v.tap("^J'ai fini")
    time.sleep(10)
    v.shot('dictee')
    assert v.find('(?i)zogbon'), 'phrase mal entendue'
    v.last('Enregistrer la vente')
    end = time.time() + 20
    while len(owner.rpc('my_till')['sales']) == sales:
        assert time.time() < end, 'vente absente de la caisse'
        time.sleep(1)
    assert stock() == before - 2, f'stock {stock()}, attendu {before - 2}'


try:
    v.sh('svc wifi enable; svc data enable')
    v.adb('emu', 'avd', 'hostmicon')
    v.fresh()
    for permission in ('POST_NOTIFICATIONS', 'RECORD_AUDIO'):
        v.sh(f'pm grant {v.pkg} android.permission.{permission}')
    admin.api(f'/v1/admin/stores/{orders.STORE}/status', status='active', reason='essai spec 122')
    owner.rpc('set_store_open', p_open=True)
    v.login()
    v.wait('^Commandes', 40)
    run_step((v,), 'V6v', 'Vente dictée', v6_dictated)
finally:
    admin.api(f'/v1/admin/stores/{orders.STORE}/status', status='suspended', reason='fin essai spec 122')
    save_logs((v,))
slow = v.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
