"""Cliente avec une autre personne (spec 122) : critères L11 à L20, écrits dans la spec avant l'essai.

La cliente est jouée sur le téléphone. La vendeuse, le proche et l'admin agissent par le vrai serveur
(partner.py), et chaque montant est relu sur le serveur, pas seulement à l'écran.
"""
import re
import secrets
import sys
import time
import uuid

import orders
import phone as trial
from partner import Partner
from phone import Phone, report, run_step, save_logs

STORE, PRODUCT = '15212efb-a469-4b2a-90d8-3858536aaf26', 'afbb07e5-2080-46a7-ba14-7146bffa1778'
RUN = secrets.token_hex(2)
c = Phone('client')


def account(who):
    return Partner(trial.ACCOUNT[f'{who}_EMAIL'], trial.ACCOUNT[f'{who}_PASSWORD'])


me_api, vendor, friend, admin = (account(w) for w in ('CLIENT', 'VENDOR', 'DELIVERY', 'ADMIN'))


def step(number, title, fn):
    return run_step((c,), number, title, fn)


def key():
    return str(uuid.uuid4())


def balance(person=me_api):
    return person.rpc('my_wallet')['balance_minor']


def settle(want, person=me_api, secs=15):
    """Attend que le solde du serveur soit [want]."""
    end = time.time() + secs
    while (now := balance(person)) != want:
        assert time.time() < end, f'solde {now}, attendu {want}'
        time.sleep(1)


def write(index, text):
    c.type(index, str(text).replace(' ', '%s'))


def click(b):
    c.d.click((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
    time.sleep(1.5)


def last(rx, secs=25):
    """Une section et sa ligne, un titre et son bouton ont parfois le même texte : le plus bas."""
    c.wait(rx, secs)
    click(max((n for n in c.nodes() if re.search(rx, n[0])), key=lambda n: n[2][1])[2])


def hide_keyboard():
    if 'mInputShown=true' in c.sh('dumpsys input_method'):
        c.d.press('back')
        time.sleep(1)


def tab(name):
    for _ in range(6):
        bar = [n for n in c.nodes() if re.search(f'^{name}', n[0]) and n[2][1] > c.d.window_size()[1] * 0.85]
        if bar:
            return click(bar[-1][2])
        c.d.press('back')
        time.sleep(1.5)
    raise AssertionError(f'onglet « {name} » introuvable')


def me(rx):
    tab('Moi')
    c.scroll_to(rx)
    last(rx)
    time.sleep(1)


def product():
    tab('Accueil')
    c.tap('^Cherche', 20)
    time.sleep(2)
    write(0, 'zogbon')
    c.sh('input keyevent ENTER')
    time.sleep(3)
    hide_keyboard()
    c.tap('Zogbon du matin', 30)
    c.wait('^Ajouter ·', 30)


def l16_wallet():
    me('^Mon wallet')
    start = balance()
    c.tap('^Recharger$', 20)
    time.sleep(2)
    c.shot('recharger')
    if c.find('^En ligne'):
        c.tap('^En ligne')
        time.sleep(1)
    write(0, 20000)
    hide_keyboard()
    last('^(Valider|Recharger)')
    settle(start + 20000)
    name = f'Fetes {RUN}'
    c.scroll_to('Nouvelle poche')
    c.tap('Nouvelle poche')
    time.sleep(1)
    write(0, name)
    hide_keyboard()
    last('^(Valider|Créer|Enregistrer)')
    c.wait(name, 15)
    c.shot('poche')
    return f'solde {start} → {start + 20000}'


def l17_people():
    me('^Mon wallet')
    c.scroll_to('^Entre proches')
    last('^Entre proches')
    c.wait('^Envoyer', 20)
    c.shot('proches')
    mine, theirs = balance(), balance(friend)
    c.tap('^Envoyer')
    time.sleep(2)
    write(0, friend.rpc('my_wallet_handle')['handle'])
    hide_keyboard()
    last('^Continuer')
    c.wait('Envoyer à Kodjo', 20)
    write(0, 500)
    hide_keyboard()
    last('^Envoyer')
    settle(mine - 500)
    settle(theirs + 500, friend)
    friend.rpc('wallet_request', p_handle=me_api.rpc('my_wallet_handle')['handle'], p_amount_minor=300,
               p_note=f'Taxi {RUN}', p_purchase=None)
    me('^Mon wallet')
    c.scroll_to('^Entre proches')
    last('^Entre proches')
    c.scroll_to('Kodjo te demande')
    c.shot('demande')
    c.tap('^Payer')
    time.sleep(2)
    if c.find('^(Confirmer|Payer)'):
        last('^(Confirmer|Payer)')
    settle(mine - 800)
    return 'envoi de 500 et demande de 300 payée'


def l18_qr():
    start = balance()
    request = vendor.rpc('create_payment_request', p_amount_minor=1200, p_key=key(), p_label=f'Essai {RUN}')
    me('^Mon wallet')
    c.tap('Payer par QR', 20)
    time.sleep(3)
    for _ in range(3):
        write(0, request['code'])
        if c.find(request['code']):
            break
        print('QR : frappe perdue par le téléphone simulé', flush=True)
    assert c.find(request['code']), 'le champ ne reçoit pas le code'
    hide_keyboard()
    assert c.find(request['code']), "l'app efface le code quand le clavier se ferme"
    last('^Continuer')
    c.wait('^Payer 1', 20)
    c.shot('qr_payer')
    last('^Payer 1')
    c.wait('payés à', 20)
    settle(start - 1200)
    seen = vendor.rpc('my_payment_request', p_id=request['id'])
    assert seen['status'] == 'paid', f"chez la vendeuse : {seen['status']}"


def l19_plus():
    start = balance()
    me('^DYM')
    c.wait('Prendre la formule|Prolonger', 20)
    c.shot('dym_plus')
    c.scroll_to('Prendre la formule|Prolonger')
    last('Prendre la formule|Prolonger')
    time.sleep(2)
    if c.find('^(Confirmer|Payer)'):
        last('^(Confirmer|Payer)')
    c.wait("Active jusqu'au", 20)
    settle(start - 1500)


def l12_haggle():
    vendor.rpc('set_haggle_limit', p_percent=20, p_product=PRODUCT)
    product()
    c.scroll_to('^Marchander')
    c.tap('^Marchander')
    c.wait('Ton prix', 15)
    write(0, 900)
    hide_keyboard()
    last('^Proposer')
    c.wait('La vendeuse propose', 15)
    c.shot('contre_offre')
    agreed = int(re.sub(r'\D', '', re.search(r'propose ([\d\s\u202f\u00a0]+)', c.find('La vendeuse propose')[0])[1]))
    assert 1200 <= agreed < 1500, f'contre-proposition à {agreed}'
    c.tap('Accepter ce prix')
    c.wait('Marché conclu', 15)
    c.tap("C'est bon")
    tab('Panier')
    c.wait('Prix marchandé', 20)
    c.shot('panier_marchande')
    return f'offre de 900, accord à {agreed}'


def groups():
    """Les achats groupés se trouvent au Marché."""
    tab('Marché')
    c.scroll_to('Achats groupés entre voisins')
    c.tap('Achats groupés entre voisins')
    time.sleep(2)


def l13_group():
    for offer in vendor.rpc('my_group_offers') or []:
        if offer['status'] == 'open':
            vendor.rpc('cancel_group_offer', p_offer=offer['id'])
    offer = vendor.rpc('create_group_offer', p_product=PRODUCT, p_group_price_minor=1100, p_min_quantity=2, p_days=1,
                       p_member_delivery_fee_minor=None)
    groups()
    c.scroll_to('Rejoindre le groupe')
    c.tap('Rejoindre le groupe', 20)
    time.sleep(2)
    c.shot('groupe')
    hide_keyboard()
    last('^(Rejoindre|Valider|Enregistrer)')
    time.sleep(3)
    friend.rpc('join_group_offer', p_offer=offer['id'], p_quantity=1)
    groups()
    c.wait('Groupe complet', 30)
    # Le produit est déjà au panier : la part doit remplacer la ligne, pas s'y ajouter au plein tarif.
    buyer = Partner(trial.ACCOUNT['CLIENT_EMAIL'], trial.ACCOUNT['CLIENT_PASSWORD'])
    buyer.rpc('cart_clear')
    buyer.rpc('cart_add', p_variant=offer['variant_id'], p_quantity=1)
    c.scroll_to('Mettre ma part au panier')
    c.tap('Mettre ma part au panier')
    time.sleep(3)
    tab('Panier')
    c.wait(r'1.?100', 20)
    c.shot('panier_groupe')


def l14_space():
    name = f'Maison {RUN}'
    me('^Mes espaces')
    c.tap('Créer un espace', 20)
    time.sleep(2)
    write(0, name)
    hide_keyboard()
    last('^Créer')
    c.wait(name, 20)
    time.sleep(2)
    space = next(s for s in me_api.rpc('my_spaces') if s['name'] == name)
    detail = me_api.rpc('space_detail', p_space=space['id'])
    friend.rpc('join_space', p_code=detail['join_code'])
    variant = friend.rpc('product_page', p_product=PRODUCT)['variants'][0]['id']
    friend.rpc('cart_clear')
    friend.rpc('cart_add', p_variant=variant, p_quantity=2)
    friend.rpc('send_cart_to_space', p_space=space['id'])
    me('^Mes espaces')
    c.scroll_to(name)
    c.tap(name)
    c.wait('Zogbon du matin', 30)
    assert c.find('Kodjo'), 'on ne sait pas qui a ajouté'
    c.shot('espace')
    c.scroll_to('Valider et passer au panier')
    c.tap('Valider et passer au panier')
    time.sleep(3)
    tab('Panier')
    c.wait('Zogbon du matin', 20)
    me_api.rpc('delete_space', p_space=space['id'])


def l15_family():
    child = friend.id
    if child not in str(me_api.rpc('my_family')):
        me('^Mon wallet')
        c.tap('^Entre proches', 20)
        c.scroll_to('Famille et argent de poche')
        c.tap('Famille et argent de poche')
        c.tap('Inviter mon enfant', 20)
        time.sleep(2)
        write(0, friend.rpc('my_wallet_handle')['handle'])
        hide_keyboard()
        last('^(Continuer|Inviter)')
        c.wait('Invitation envoyée', 20)
        friend.rpc('family_accept', p_parent=me_api.id)
    me('^Mon wallet')
    c.tap('^Entre proches', 20)
    c.scroll_to('Famille et argent de poche')
    c.tap('Famille et argent de poche')
    c.wait('Kodjo', 20)
    c.scroll_to('Argent de poche et plafond|^Modifier')
    c.tap('Argent de poche et plafond|^Modifier')
    time.sleep(2)
    c.shot('plafond')
    fields = [n for n in c.nodes() if 'EditText' in n[1]]
    write(len(fields) - 1, 200)
    hide_keyboard()
    last('^Enregistrer')
    c.wait('sur 200', 20)
    c.shot('famille')
    request = vendor.rpc('create_payment_request', p_amount_minor=400, p_key=key(), p_label='Plafond')
    try:
        friend.rpc('pay_payment_request', p_code=request['code'], p_key=key())
    except AssertionError as refused:
        return f'achat de 400 refusé ({str(refused)[:60]})'
    finally:
        me_api.rpc('family_set_rules', p_child=child, p_allowance_minor=None, p_every_days=None, p_daily_limit_minor=None)
    raise AssertionError('achat au-dessus du plafond accepté')


def l11_review():
    # Une commande neuve, livrée : elle n'a pas encore d'avis et vient en tête.
    order = orders.place(me_api)
    orders.advance(vendor, order, *orders.READY, ('ready', 'out_for_delivery'), ('out_for_delivery', 'delivered'))
    me('^Mes commandes')
    again = c.scroll_to('^(Recommander|Commander à nouveau)')
    c.d.click(200, again[1] - 50)
    time.sleep(3)
    c.scroll_to('Donner mon avis')
    c.tap('Donner mon avis')
    c.tap('^5 étoiles', 15)
    text = f'Tres frais {RUN}'
    write(0, text)
    hide_keyboard()
    c.scroll_to('Publier mon avis')
    c.tap('Publier mon avis')
    c.wait('Merci pour ton avis', 20)
    c.shot('avis')
    assert text in str(vendor.rpc('my_store_reviews', p_limit=30)), 'avis absent chez la vendeuse'
    assert text in str(friend.rpc('store_reviews', p_store=STORE, p_limit=30)), 'avis absent de la boutique'


def l20_again():
    me('^Mes commandes')
    c.scroll_to('^(Recommander|Commander à nouveau)')
    c.tap('^(Recommander|Commander à nouveau)')
    time.sleep(4)
    tab('Panier')
    c.wait('Zogbon du matin', 20)


def start():
    c.sh('svc wifi enable; svc data enable')
    c.fresh()
    for permission in ('POST_NOTIFICATIONS', 'CAMERA'):
        c.sh(f'pm grant {c.pkg} android.permission.{permission}')
    admin.store_status(STORE, 'active', 'essai spec 122')
    vendor.rpc('set_store_open', p_open=True)
    c.login()
    c.wait('^Accueil', 40)


STEPS = (('L16', 'Wallet : recharger, poche', l16_wallet), ('L17', 'Entre proches', l17_people),
         ('L18', 'Payer par QR', l18_qr), ('L19', 'DYM+', l19_plus), ('L12', 'Marchander', l12_haggle),
         ('L13', 'Achat groupé', l13_group), ('L14', 'Espace partagé', l14_space), ('L15', 'Famille', l15_family),
         ('L11', 'Avis', l11_review), ('L20', 'Commander à nouveau', l20_again))
try:
    start()
    for number, title, fn in STEPS:
        step(number, title, fn)
finally:
    # La boutique d'essai ne reste jamais visible des vraies clientes.
    admin.store_status(STORE, 'suspended', 'fin essai spec 122')
    save_logs((c,))
slow = c.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
