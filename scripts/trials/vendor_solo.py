"""Vendeuse (spec 122) : critères V2 à V19, écrits dans la spec avant l'essai.

Chaque geste est fait dans l'app vendeuse. Ce que voit la cliente est relu sur le vrai serveur,
avec les droits de la cliente (partner.py).
"""
import re
import secrets
import sys
import time
import urllib.parse
import urllib.request
import uuid

import orders
import phone as trial
from hands import Hands
from partner import Partner
from phone import report, run_step, save_logs

STORE, PRODUCT = '15212efb-a469-4b2a-90d8-3858536aaf26', 'afbb07e5-2080-46a7-ba14-7146bffa1778'
HERE = {'p_latitude': 6.1680, 'p_longitude': 1.2260}
RUN = secrets.token_hex(2)
v = Hands('vendor')
owner, client, friend, admin = (Partner(trial.ACCOUNT[f'{w}_EMAIL'], trial.ACCOUNT[f'{w}_PASSWORD'])
                                for w in ('VENDOR', 'CLIENT', 'DELIVERY', 'ADMIN'))


def seen():
    """La fiche du produit, telle que la cliente la lit."""
    return client.rpc('product_page', p_product=PRODUCT)


def until(check, what, secs=20):
    end = time.time() + secs
    while time.time() < end:
        if value := check():
            return value
        time.sleep(1)
    raise AssertionError(f'serveur : {what}')


def save_price(amount):
    v.tab('Catalogue')
    v.scroll_to('Zogbon du matin')
    v.tap('Zogbon du matin')
    v.wait('Modifier le produit|Prix et stock', 20)
    v.scroll_to(r'1.?\d00 \| Prix')
    price = next(i for i, n in enumerate(v.fields()) if re.search(r'\| Prix$', n[0]))
    v.write(price, amount, clear=True)
    v.shot('prix')
    v.scroll_to('^Enregistrer')
    v.last('^Enregistrer')
    until(lambda: seen()['price_minor'] == amount, f"prix {seen()['price_minor']}, attendu {amount}")


def v4_price_stock():
    save_price(1400)
    save_price(1500)
    v.tab('Catalogue')
    switch = '^(En stock|Rupture), Zogbon'
    v.scroll_to(switch)
    v.tap(switch)
    until(lambda: not seen()['available'], 'le produit en rupture reste en vente')
    v.shot('rupture')
    v.tap(switch)
    until(lambda: seen()['available'], 'le produit ne revient pas en vente')


def v19_open():
    v.tab("Aujourd'hui")
    v.scroll_to('^Ouverte', up=True)
    v.tap('^Ouverte')
    until(lambda: not client.rpc('store_page', p_store=STORE)['open_now'], 'la cliente la voit ouverte')
    v.tap('^Fermée')
    until(lambda: client.rpc('store_page', p_store=STORE)['open_now'], 'la cliente la voit fermée')
    v.tab('Catalogue')
    v.tap('Outils du catalogue')
    v.tap('Prix de fin de marché')
    v.wait('Lancer', 20)
    v.shot('fin_de_marche')
    v.tap('^Lancer')
    low = until(lambda: (p := seen()['end_of_market']) and p, 'pas de prix de fin de marché')
    v.tap('Arrêter la fin de marché', 20)
    until(lambda: not seen()['end_of_market'], 'la fin de marché continue')
    return str(low)[:80]


def v6_till():
    before = owner.rpc('my_till')
    v.row('Boutique', '^Mon argent')
    v.tap('^Caisse', 20) if v.find('^Caisse') else None
    v.tap('Vente cash', 20)
    time.sleep(2)
    v.shot('vente')
    v.write(0, f'2 zogbon {RUN}')
    v.write(1, 3000)
    v.last('Enregistrer la vente')
    time.sleep(3)
    after = owner.rpc('my_till')
    assert RUN in str(after) and RUN not in str(before), 'vente absente de la caisse'


def v5_today():
    order = orders.place(client)
    orders.advance(owner, order, *orders.READY, ('ready', 'out_for_delivery'), ('out_for_delivery', 'delivered'))
    # Une vente compte quand l'argent est reçu.
    owner.api(f'/v1/orders/{order}/cash-collected')
    v.tab("Aujourd'hui")
    v.scroll_to('^Bonjour', up=True)
    v.d.swipe(360, 500, 360, 1200, 0.3)
    time.sleep(5)
    board = owner.rpc('my_vendor_dashboard', p_period='day')
    v.shot('aujourdhui')
    numbers = {re.sub(r'\D', '', t) for t in re.findall(r'\d[\d\s\u202f\u00a0]*', v.text())}
    money = {k: x for k, x in board.items() if k.endswith('_minor') and isinstance(x, int) and x > 0}
    assert money, f'aucun montant au tableau : {list(board)}'
    assert any(str(x) in numbers for x in money.values()), f'{money} absents de l\'écran'
    return str(money)[:90]


def sheet(button):
    """Ouvre une feuille et attend son premier champ."""
    v.tap(button, 20)
    for retry in (True, False):
        end = time.time() + 6
        while time.time() < end:
            if v.fields():
                return
            time.sleep(1)
        v.shot(f'sans_feuille_{retry}')
        assert retry, f'« {button} » n\'ouvre rien'
        print(f'ATTENTION : premier toucher sans effet sur « {button} »', flush=True)
        v.tap(button, 20)


def v7_credit():
    name, start = f'Afi {RUN}', owner.rpc('my_credits')['total_minor']
    v.row('Boutique', '^Mon argent')
    v.tap('^Ardoise', 20)
    v.tap('Nouvelle cliente', 20)
    time.sleep(1)
    v.write(0, name)
    v.write(1, '+22890112233')
    v.last("Ouvrir l'ardoise")
    v.scroll_to(name)
    if not v.find('Elle prend à crédit'):
        v.tap(name)
    sheet('Elle prend à crédit')
    v.write(0, 2000)
    v.last('^(Enregistrer|Elle prend)')
    until(lambda: owner.rpc('my_credits')['total_minor'] == start + 2000, 'dette de 2000 absente')
    time.sleep(2)
    sheet('Elle rembourse')
    v.write(0, 500)
    v.last('^(Enregistrer|Elle rembourse)')
    until(lambda: owner.rpc('my_credits')['total_minor'] == start + 1500, 'reste de 1500 absent')
    v.shot('ardoise')
    assert v.find('Relancer sur WhatsApp') or v.scroll_to('Relancer sur WhatsApp')


def v8_staff():
    email = trial.ACCOUNT['DELIVERY_EMAIL']
    v.row('Boutique', '^Équipe')
    time.sleep(2)
    v.tap('Invite', 20) if not v.fields() else None
    v.write(0, email)
    v.tap('^Préparatrice')
    v.last('^Inviter')
    until(lambda: email in str(owner.rpc('my_store_staff')), 'invitation absente')
    try:
        friend.rpc('my_till')
    except AssertionError:
        return 'la préparatrice ne lit pas la caisse'
    finally:
        owner.rpc('remove_store_staff', p_email=email)
    raise AssertionError("la préparatrice lit l'argent")


def v10_publish():
    text = f'Arrivage du matin {RUN}'
    v.row('Boutique', '^Mes statuts et vidéos')
    v.tap('^Publier', 20)
    time.sleep(2)
    v.shot('publier')
    v.tap('Écrire un statut', 20)
    time.sleep(1)
    v.write(0, text)
    v.scroll_to('Publier le statut')
    v.last('Publier le statut')
    until(lambda: text in str(client.rpc('content_stories', **HERE)), 'statut invisible pour la cliente', 30)
    v.row('Boutique', '^Mes statuts et vidéos')
    v.tap('^Publier', 20)
    v.tap('^Vidéo', 20)
    v.tap('^Galerie', 20)
    time.sleep(5)
    v.first_photo()
    v.wait('Vidéo prête', 60)
    v.write(-1, f'Video {RUN}')
    v.scroll_to('Publier la vidéo')
    v.last('Publier la vidéo')
    until(lambda: f'Video {RUN}' in str(owner.rpc('my_contents')), 'vidéo absente', 120)


def v11_broadcast():
    text = f'Gombo frais ce matin {RUN}'
    v.row('Boutique', '^Relancer mes clientes')
    time.sleep(2)
    v.shot('relance')
    if v.find('déjà relancé'):
        return 'une relance par jour : déjà faite, limite affichée'
    v.scroll_to('Toutes mes clientes')
    v.tap('Toutes mes clientes')
    v.write(0, text)
    v.scroll_to('^Envoyer')
    v.last('^Envoyer')
    v.wait('Message envoyé à', 30)
    until(lambda: text in str(client.rpc('my_notifications')), 'notification absente chez la cliente', 30)


def v12_share():
    v.row('Boutique', '^Partager ma boutique')
    time.sleep(6)
    v.shot('partage')
    # Sans WhatsApp, Android ouvre le même lien dans le navigateur : il porte le message et l'adresse.
    sent = v.sh("dumpsys activity activities | grep -oE 'dat=[^ ]+|url=[^ ]+'") + ' ' + v.sh('dumpsys activity intents')
    links = re.findall(r'https?://[^\s¦|&"}]+', urllib.parse.unquote_plus(sent + ' ' + v.text()))
    link = [x for x in links if 'wa.me' not in x and 'whatsapp' not in x]
    assert link, f'aucun lien de boutique dans le partage ({len(links)} liens vus)'
    request = urllib.request.Request(link[0], headers={'user-agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(request, timeout=30) as page:
        assert 'Essai livraison' in page.read().decode(), 'la page ne montre pas la boutique'
    v.d.press('back')


def v13_wholesale():
    v.row('Boutique', '^Achats de gros')
    time.sleep(3)
    if not v.find('Nouvelle offre'):
        v.scroll_to('Je suis grossiste')
        b = v.find('Je suis grossiste')[2]
        v.d.click(v.d.window_size()[0] - 90, (b[1] + b[3]) // 2)
    v.scroll_to('Nouvelle offre')
    v.tap('Nouvelle offre', 20)
    time.sleep(2)
    v.shot('gros')
    v.last('^Zogbon du matin')
    v.write(0, 1000)
    v.write(1, 10)
    v.scroll_to("Publier l'offre")
    v.last("Publier l'offre")
    until(lambda: 'Zogbon' in str(owner.rpc('wholesale_board')), 'offre de gros absente')


def v14_group():
    for offer in owner.rpc('my_group_offers') or []:
        if offer['status'] == 'open':
            owner.rpc('cancel_group_offer', p_offer=offer['id'])
    v.row('Boutique', '^Offres groupées')
    v.tap('Nouvelle offre groupée', 20)
    time.sleep(2)
    v.shot('offre_groupee')
    v.last('^Zogbon du matin')
    v.write(0, 1100)
    v.write(1, 2)
    v.scroll_to("Publier l'offre")
    v.last("Publier l'offre")
    near = lambda: [o for o in client.rpc('group_offers_near', p_zone=None, **HERE) or [] if o['store_id'] == STORE]
    offer = until(near, 'offre invisible pour la cliente')[0]
    client.rpc('join_group_offer', p_offer=offer['id'], p_quantity=2)
    v.row('Boutique', '^Offres groupées')
    v.wait('Groupe complet', 20)


def v15_haggle():
    v.tab('Catalogue')
    v.tap('Outils du catalogue')
    v.tap('^Marchandage')
    time.sleep(2)
    v.shot('marchandage')
    v.scroll_to('10 %')
    v.tap('10 %')
    until(lambda: owner.rpc('set_haggle_limit', p_percent=None, p_product=PRODUCT)['store_percent'] == 10, 'limite non gardée')
    variant = seen()['variants'][0]['id']
    answer = client.rpc('propose_haggle', p_variant=variant, p_quantity=1, p_offer_minor=1400)
    assert 'accepted' in str(answer) or '1400' in str(answer), str(answer)[:150]


def v16_review():
    reply = f'Merci beaucoup {RUN}'
    assert owner.rpc('my_store_reviews', p_limit=5)['reviews'], 'aucun avis : lancer L11 avant'
    v.row('Boutique', '^Mes avis')
    v.tap('^Répondre|Modifier ma réponse', 20)
    time.sleep(1)
    v.write(0, reply, clear=True)
    v.last('Publier la réponse')
    until(lambda: reply in str(client.rpc('store_reviews', p_store=STORE, p_limit=30)), 'réponse invisible')


def v17_money():
    before = owner.rpc('my_till')
    v.row('Boutique', '^Mon argent')
    v.tap('^Caisse', 20) if v.find('^Caisse') else None
    v.scroll_to('Mon solde chez DYM')
    v.shot('solde')
    v.scroll_to('Verser mon solde')
    v.tap('Verser mon solde')
    time.sleep(2)
    if v.fields():
        v.write(0, 500, clear=True)
    v.last('^Verser')
    until(lambda: owner.rpc('my_till') != before, 'solde inchangé')


def v18_pro():
    owner.rpc('wallet_topup_simulated', p_amount_minor=5000, p_key=str(uuid.uuid4()))
    v.row('Boutique', '^Pro et visibilité')
    v.wait('Prendre la formule|Prolonger', 20)
    v.shot('pro')
    v.tap('Prendre la formule|Prolonger')
    time.sleep(2)
    if v.find('^(Confirmer|Payer)'):
        v.last('^(Confirmer|Payer)')
    v.wait("Active jusqu'au", 20)


def v2_product():
    known = {p['id'] for p in owner.rpc('my_products')}
    v.tab('Catalogue')
    v.tap('Ajouter un produit')
    # L'appareil photo s'ouvre d'abord ; en sortir laisse choisir dans la galerie.
    time.sleep(6)
    if not v.find('Choisir dans la galerie'):
        v.d.press('back')
    v.wait('Choisir dans la galerie', 20)
    time.sleep(2)
    v.shot('ajout')
    v.tap('Choisir dans la galerie')
    time.sleep(5)
    v.first_photo()
    v.wait('Proposé par DYM|Remplis la fiche', 60)
    assert v.find('Proposé par DYM'), "l'IA n'a rien proposé"
    v.shot('fiche_proposee')
    for _ in range(3):
        if v.find('^Publier le produit'):
            break
        price = [i for i, n in enumerate(v.fields()) if re.search('Prix|F CFA', n[0])]
        if price:
            v.write(price[0], 700, clear=True)
        v.last('^Continuer')
        time.sleep(2)
    price = [i for i, n in enumerate(v.fields()) if re.search('Prix|F CFA', n[0])]
    if price:
        v.write(price[0], 700, clear=True)
    v.scroll_to('^Publier le produit')
    v.last('^Publier le produit')
    new = until(lambda: [p for p in owner.rpc('my_products') if p['id'] not in known], 'produit absent', 40)
    assert client.rpc('product_page', p_product=new[0]['id']), 'produit invisible pour la cliente'
    owner.rpc('archive_product', p_id=new[0]['id'], p_archived=True)
    return new[0]['name']


def v3_import():
    v.tab('Catalogue')
    v.tap('Outils du catalogue')
    v.tap('Importer des produits')
    time.sleep(2)
    v.write(0, f'Tomates {RUN};500;tas;Legumes;40')
    v.tap('^Vérifier', 20)
    v.shot('import')
    v.scroll_to('^Importer 1')
    v.last('^Importer 1')
    v.wait('1 brouillon créé', 30)


STEPS = (('V4', 'Prix, stock et rupture', v4_price_stock), ('V19', 'Fermer, rouvrir, fin de marché', v19_open),
         ('V6', 'Caisse : vente tapée', v6_till), ('V5', "Aujourd'hui", v5_today), ('V7', 'Ardoise', v7_credit),
         ('V8', 'Équipe', v8_staff), ('V10', 'Statut et vidéo', v10_publish), ('V11', 'Relancer', v11_broadcast),
         ('V12', 'Partager la boutique', v12_share), ('V13', 'Achat de gros', v13_wholesale),
         ('V14', 'Offre groupée', v14_group), ('V15', 'Marchandage', v15_haggle), ('V16', 'Répondre à un avis', v16_review),
         ('V17', 'Versement', v17_money), ('V18', 'Offre Pro', v18_pro), ('V2', 'Produit depuis une photo', v2_product),
         ('V3', 'Import', v3_import))
try:
    v.sh('svc wifi enable; svc data enable')
    v.fresh()
    for permission in ('POST_NOTIFICATIONS', 'CAMERA', 'RECORD_AUDIO'):
        v.sh(f'pm grant {v.pkg} android.permission.{permission}')
    admin.api(f'/v1/admin/stores/{STORE}/status', status='active', reason='essai spec 122')
    owner.rpc('set_store_open', p_open=True)
    v.login()
    v.wait('^Commandes', 40)
    for name in ('tomates.jpg', 'etal.mp4'):
        v.adb('push', f'essai/{name}', f'/sdcard/Pictures/{name}')
        v.sh(f'am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/{name}')
    for number, title, fn in STEPS:
        run_step((v,), number, title, fn)
finally:
    # La boutique d'essai ne reste jamais visible des vraies clientes.
    admin.api(f'/v1/admin/stores/{STORE}/status', status='suspended', reason='fin essai spec 122')
    save_logs((v,))
slow = v.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
