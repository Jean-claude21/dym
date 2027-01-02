"""Création d'un compte neuf dans l'app, avec le vrai code reçu par e-mail."""
import secrets
import time

import mailbox
import phone as trial


def prepare(who):
    """Identifiants jetables, à la même forme que les autres comptes d'essai."""
    tag = f'dym-e2e-{who}-{secrets.token_hex(3)}'
    trial.ACCOUNT[f'{who.upper()}_EMAIL'] = email = mailbox.address(tag)
    trial.ACCOUNT[f'{who.upper()}_PASSWORD'] = password = secrets.token_hex(8)
    print(f'::add-mask::{email}\n::add-mask::{password}')
    return tag, email, password


def sign_up(hands, tag, email, password, name, place='tokoin'):
    """De l'écran de bienvenue jusqu'à l'entrée dans l'app ; rend l'attente du code."""
    hands.launch()
    hands.tap('Continuer avec mon email', 90)
    time.sleep(2)
    if hands.find('Pas de compte'):
        hands.tap('Pas de compte')
        time.sleep(1)
    for index, text in enumerate((email, password, password)):
        hands.type(index, text)
    if 'mInputShown=true' in hands.sh('dumpsys input_method'):
        hands.d.press('back')
        time.sleep(1)
    since = time.time()
    hands.last('^Créer mon compte$')
    hands.wait('Entre le code', 40)
    digits, waited = mailbox.code(tag, since)
    hands.type(0, digits)
    hands.wait('Dernière étape', 40)
    hands.write(0, name)
    hands.tap('^Choisir sur la carte')
    time.sleep(8)
    hands.type(0, place)
    # Le résultat « Tokoin · Lomé », et non le champ où le mot vient d'être écrit.
    hands.tap(f'(?i)^{place} · ', 20)
    time.sleep(5)
    hands.tap("^(C'est ici|Livrer ici)", 20)
    hands.wait('Dernière étape', 15)
    box = hands.scroll_to("J'accepte les conditions")
    hands.d.click(box[0] + 40, (box[1] + box[3]) // 2)
    time.sleep(1)
    hands.last("^C'est parti$")
    return waited
