"""Admin (spec 122) : critères M1 à M11, écrits dans la spec avant l'essai.

Les gestes de l'équipe sont faits dans l'admin web ; leur effet est relu sur le vrai serveur avec les
droits de la cliente, de la vendeuse ou de l'équipe.
"""
import re
import sys
import time
import uuid

import orders
import phone as trial
from admin import Admin
from partner import Partner
from phone import report, run_step

STORE, PRODUCT = orders.STORE, orders.PRODUCT
RUN = uuid.uuid4().hex[:4]
HERE = {'p_latitude': 6.1680, 'p_longitude': 1.2260}
boss, client, vendor, friend = (Partner(trial.ACCOUNT[f'{w}_EMAIL'], trial.ACCOUNT[f'{w}_PASSWORD'])
                                for w in ('ADMIN', 'CLIENT', 'VENDOR', 'DELIVERY'))
run = {}


class Desk(Admin):
    """L'admin, avec les gestes de ses formulaires."""

    def alive(self):
        return True

    def focused(self):
        """Nom et contenu du champ actif."""
        return self.page.evaluate("""() => { const e = document.activeElement;
          return /INPUT|TEXTAREA/.test(e.tagName) ? [e.getAttribute('aria-label') || '', e.value] : ['', null]; }""")

    def write(self, label, text):
        time.sleep(1)
        box = self.page.locator(f'flt-semantics input[aria-label*="{label}"], flt-semantics textarea[aria-label*="{label}"]')
        box = box if box.count() else self.page.locator('flt-semantics input, flt-semantics textarea')
        for attempt in range(4):
            # Une fenêtre qui s'ouvre place déjà le curseur : la toucher encore ferait perdre la saisie.
            if attempt or label not in self.focused()[0]:
                box.last.click()
                time.sleep(0.8)
            self.page.keyboard.press('Control+A')
            self.page.keyboard.type(str(text), delay=30)
            time.sleep(1.5)
            if self.focused()[1] == str(text):
                return
        raise AssertionError(f'admin : « {label} » ne reçoit pas la saisie')

    def last(self, rx, secs=20):
        """Le bouton d'une fenêtre porte souvent le même texte que celui qui l'a ouverte : le dernier."""
        self.wait(rx, secs)
        _, x, y, w, h = [n for n in self.nodes() if re.search(rx, n[0], re.M)][-1]
        self.page.mouse.click(x + w / 2, y + h / 2)
        time.sleep(2)

    def unfold(self, rx, inside):
        """Le titre repliable est fondu dans le texte de sa carte : on descend la carte jusqu'à l'ouvrir."""
        _, x, y, w, h = self.find(rx)
        for step in range(8, max(int(h), 9), 14):
            self.page.mouse.click(x + w / 2, y + step)
            time.sleep(1)
            if self.find(inside):
                return
        raise AssertionError(f'admin : « {rx} » ne se déplie pas')

    def has(self, amount):
        return str(amount) in re.sub(r'[\s\u202f\u00a0]', '', self.text())


a = Desk()


def until(check, what, secs=20):
    end = time.time() + secs
    while time.time() < end:
        if value := check():
            return value
        time.sleep(1)
    raise AssertionError(f'serveur : {what}')


def status(order):
    return client.rpc('my_order', p_id=order)['status']


def reference(order):
    found = boss.rpc('admin_orders', p_filter='all', p_query=None, p_limit=20, p_offset=0)
    rows = found if isinstance(found, list) else next(v for v in found.values() if isinstance(v, list))
    return next(r for r in rows if r['id'] == order)['reference']


def logged(action_rx, entity):
    entries = boss.rpc('admin_audit', p_limit=40, p_offset=0)['entries']
    return any(re.search(action_rx, e['action']) and e['entity_id'] == entity for e in entries)


def m1_dashboard():
    a.menu('Tableau de bord')
    a.tap("^Aujourd.hui")
    time.sleep(4)
    now = boss.rpc('admin_overview', p_period='day')['current']
    a.shot('tableau')
    for name, amount in (('commandes', now['orders']), ('ventes', (now['sales'] or [{}])[0].get('amount_minor'))):
        assert amount is None or a.has(amount), f'{name} : {amount} absent'
    return f"{now['orders']} commande(s) aujourd'hui"


def m2_live():
    run['order'] = orders.place(client)
    run['ref'] = reference(run['order'])
    a.menu('Opérations')
    time.sleep(4)
    a.shot('operations')
    a.menu('Commandes')
    a.wait(re.escape(run['ref']), 30)


def m3_order():
    a.menu('Commandes')
    a.tap(re.escape(run['ref']))
    a.wait('Forcer un statut', 20)
    a.shot('commande')
    a.unfold('Forcer un statut', 'Choisis un statut')
    a.tap('Choisis un statut')
    a.last('^Acceptée')
    a.write('Raison', f'essai {RUN}')
    a.tap('^Appliquer')
    until(lambda: status(run['order']) == 'accepted', "la cliente ne voit pas « acceptée »")
    assert vendor.rpc('my_store_order', p_id=run['order'])['status'] == 'accepted', 'la vendeuse non plus'
    a.last('^Annuler la commande|^Annuler et rembourser')
    a.write('Raison', f'essai {RUN}')
    a.last('^Annuler la commande$|^Annuler et rembourser$')
    until(lambda: status(run['order']) == 'cancelled', "l'annulation n'arrive pas chez la cliente")


def m4_store():
    def visible():
        try:
            return bool(client.rpc('store_page', p_store=STORE))
        except AssertionError:
            return False
    assert visible(), 'boutique absente avant la suspension'
    a.menu('Boutiques')
    a.write('Nom de la boutique', 'Essai livraison')
    a.page.keyboard.press('Enter')
    time.sleep(2)
    a.tap('Essai livraison')
    a.shot('boutique')
    a.tap('Suspendre la boutique')
    a.write('Raison', f'essai {RUN}')
    a.last('^Suspendre')
    until(lambda: not visible(), 'boutique suspendue encore visible')
    a.tap('Réactiver la boutique')
    a.write('Raison', f'essai {RUN}')
    a.last('^Réactiver')
    until(visible, 'boutique réactivée invisible')
    vendor.rpc('set_store_open', p_open=True)


def m5_client():
    card = boss.rpc('admin_client', p_user=client.id)
    a.menu('Clientes')
    a.write('Prénom ou e-mail', trial.ACCOUNT['CLIENT_EMAIL'])
    a.page.keyboard.press('Enter')
    time.sleep(3)
    a.tap('^Awa')
    a.wait('Dernières commandes', 20)
    a.shot('cliente')
    count = card.get('orders') if isinstance(card.get('orders'), int) else card.get('order_count')
    assert count is None or a.has(count), f'{count} commandes absent de la fiche'


def m6_support():
    client.rpc('open_ticket', p_app='client', p_subject='other', p_body=f'Bonjour, essai {RUN}', p_order=None)
    a.menu('Support')
    a.tap(f'essai {RUN}|^Awa', 30)
    a.write('Écrire une réponse', f'Bien recu {RUN}')
    a.shot('support')
    a.tap('^Répondre')
    until(lambda: f'Bien recu {RUN}' in str(client.rpc('my_tickets', p_app='client')), 'réponse invisible')
    a.tap('Fermer le ticket')


def m7_finance():
    assert boss.rpc('admin_ledger_check') == [], 'le grand livre signale un écart'
    a.menu('Finances')
    a.tap('^Revenus')
    a.tap('^Ce mois')
    time.sleep(3)
    total = next(t for t in boss.rpc('admin_revenue', p_period='month')['totals'] if t['currency_code'] == 'XOF')
    a.shot('finances')
    for name in ('sales_minor', 'commission_minor', 'net_minor'):
        assert a.has(total[name]), f'{name} : {total[name]} absent'
    return f"{total['sales_minor']} F de ventes, grand livre sans écart"


def m8_moderation():
    text = f'Statut a retirer {RUN}'
    story = {'id': str(uuid.uuid4())}
    vendor.rpc('save_content', p_content={'id': story['id'], 'kind': 'story', 'text': text})
    until(lambda: story['id'] in str(client.rpc('content_stories', **HERE)), 'statut invisible au départ')
    client.rpc('report', p_target_type='content', p_target_id=story['id'], p_reason='spam', p_note=None)
    a.menu('Modération')
    a.tap('^(Statut|Vidéo)', 30)
    a.write('Raison', f'essai {RUN}')
    a.shot('moderation')
    a.tap('^Retirer')
    until(lambda: story['id'] not in str(client.rpc('content_stories', **HERE)), 'le statut reste visible')


def m9_price():
    config = boss.rpc('admin_delivery_config', p_country='TG')['pricing']
    client.rpc('cart_clear')
    client.rpc('cart_add', p_variant=client.rpc('product_page', p_product=PRODUCT)['variants'][0]['id'], p_quantity=1)
    address = next(x for x in client.rpc('my_addresses') if x['is_default'])['id']
    fee = lambda: client.rpc('my_cart', p_address=address)['delivery_fee_minor']
    before, old = fee(), config['base_fee_minor']
    try:
        a.menu('Livraison')
        a.wait('Calcul des frais', 30)
        a.write('Prise en charge', old + 100)
        a.shot('tarif')
        # Le premier « Enregistrer » de la page est celui du calcul des frais.
        save = min((n for n in a.nodes() if n[0].startswith('Enregistrer')), key=lambda n: n[2])
        a.page.mouse.click(save[1] + save[3] / 2, save[2] + save[4] / 2)
        until(lambda: fee() > before, f'frais toujours à {before}')
        return f'{before} F puis {fee()} F'
    finally:
        # Le tarif du staging revient toujours à sa valeur de départ.
        boss.rpc('admin_set_delivery_pricing', p_country='TG', p_city=config['city_id'],
                 p_pricing={k: v for k, v in config.items() if k not in ('city_id', 'country_code', 'currency_code')})
        client.rpc('cart_clear')
        assert fee() == before or boss.rpc('admin_delivery_config', p_country='TG')['pricing'] == config, 'tarif non remis'


def m10_role():
    email = trial.ACCOUNT['DELIVERY_EMAIL']
    boss.rpc('admin_invite_admin', p_email=email, p_role='support')
    other = None
    try:
        try:
            friend.rpc('admin_revenue', p_period='month')
        except AssertionError:
            pass
        else:
            raise AssertionError('le support lit les finances par le serveur')
        keep = {k: trial.ACCOUNT[k] for k in ('ADMIN_EMAIL', 'ADMIN_PASSWORD')}
        trial.ACCOUNT.update(ADMIN_EMAIL=email, ADMIN_PASSWORD=trial.ACCOUNT['DELIVERY_PASSWORD'])
        other = a.browser.new_context(viewport={'width': 1440, 'height': 900}, locale='fr-FR').new_page()
        mine, a.page = a.page, other
        try:
            other.goto('http://localhost:5558', wait_until='load')
            a._semantics()
            try:
                a.login()
                time.sleep(4)
            finally:
                a.shot('role_support')
            seen = a.text()
        finally:
            a.page = mine
            trial.ACCOUNT.update(keep)
        assert 'Support' in seen, 'le support ne voit pas son écran'
        assert 'Finances' not in seen and 'Configuration' not in seen, 'le support voit finances ou réglages'
    finally:
        boss.rpc('admin_remove_admin', p_email=email)
        other and other.close()


def m11_audit():
    a.menu('Journal')
    time.sleep(4)
    a.shot('journal')
    for name, entity in (('commande', run['order']), ('boutique', STORE)):
        assert logged('.', entity), f'{name} absente du journal'
    assert a.find(f'essai {RUN}') or a.find('Boutique réactivée'), "le journal à l'écran ne montre pas les gestes"


STEPS = (('M2', 'Opérations en direct', m2_live), ('M1', 'Tableau de bord', m1_dashboard),
         ('M3', 'Commande forcée puis annulée', m3_order), ('M4', 'Suspendre puis rouvrir', m4_store),
         ('M5', 'Chercher une cliente', m5_client), ('M6', 'Répondre au support', m6_support),
         ('M7', 'Finances', m7_finance), ('M8', 'Retirer un contenu', m8_moderation),
         ('M9', 'Changer un tarif', m9_price), ('M10', 'Rôle support', m10_role), ('M11', 'Journal', m11_audit))
try:
    boss.api(f'/v1/admin/stores/{STORE}/status', status='active', reason='essai spec 122')
    vendor.rpc('set_store_open', p_open=True)
    a.login()
    for number, title, fn in STEPS:
        run_step((a,), number, title, fn)
finally:
    if run.get('order') and status(run['order']) not in ('delivered', 'cancelled', 'refused'):
        boss.api(f'/v1/admin/orders/{run["order"]}/cancel', expected=status(run['order']), reason='fin essai spec 122')
    boss.api(f'/v1/admin/stores/{STORE}/status', status='suspended', reason='fin essai spec 122')
    a.close()
sys.exit(report())
