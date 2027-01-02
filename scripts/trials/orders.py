"""Une commande passée et menée par le vrai serveur, pour les essais qui n'en jouent que la suite."""
import uuid

import partner

STORE, PRODUCT = '15212efb-a469-4b2a-90d8-3858536aaf26', 'afbb07e5-2080-46a7-ba14-7146bffa1778'


def place(client, quantity=1):
    """Commande cash livrée à l'adresse par défaut de la cliente ; rend son identifiant."""
    client.rpc('cart_clear')
    client.rpc('cart_add', p_variant=client.rpc('product_page', p_product=PRODUCT)['variants'][0]['id'],
               p_quantity=quantity)
    address = next(a for a in client.rpc('my_addresses') if a['is_default'])
    cart = client.rpc('my_cart', p_address=address['id'])
    cash = next(m for m in cart['payment_methods'] if m.get('provider_code') == 'cash' or m.get('kind') == 'cash')
    known = {o['id'] for o in client.rpc('my_orders', p_limit=20)}
    # L'API exige une clé qui empêche une double commande : elle voyage dans un en-tête.
    partner._call(f'{partner._CONFIG["DYM_FUNCTIONS_URL"].rstrip("/")}/v1/orders',
                  {'address_id': address['id'], 'payment_method_id': cash['id'],
                   'modes': {STORE: 'delivery'}},
                  {**client._headers, 'Idempotency-Key': str(uuid.uuid4())})
    return next(o['id'] for o in client.rpc('my_orders', p_limit=20) if o['id'] not in known)


def advance(person, order, *steps):
    """Fait passer la commande par [steps] : ('pending', 'accepted'), ('accepted', 'preparing')…"""
    for was, to in steps:
        person.api(f'/v1/orders/{order}/transitions', to=to, expected=was)


READY = (('pending', 'accepted'), ('accepted', 'preparing'), ('preparing', 'ready'))
