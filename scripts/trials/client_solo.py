"""Cliente seule (spec 122) : compte neuf créé dans l'app, puis chaque fonction qui n'engage aucune boutique.

Critères L1, L3 à L10 et L21 à L23, écrits dans la spec avant l'essai. Aucune commande n'est passée.
"""
import re
import secrets
import sys
import time

import mailbox
import phone as trial
from partner import Partner
from phone import Phone, report, run_step, save_logs

c = Phone('client')
RUN = secrets.token_hex(3)
# Compte d'essai jetable : même forme que les autres, pour être rangé avec eux.
TAG = f'dym-e2e-solo-{RUN}'
trial.ACCOUNT['CLIENT_EMAIL'] = EMAIL = mailbox.address(TAG)
trial.ACCOUNT['CLIENT_PASSWORD'] = PASSWORD = secrets.token_hex(8)
print(f'::add-mask::{EMAIL}\n::add-mask::{PASSWORD}')


def step(number, title, fn, always=False):
    return run_step((c,), number, title, fn, always)


def write(index, text):
    c.type(index, text.replace(' ', '%s'))


def click(b):
    c.d.click((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
    time.sleep(1.5)


def last(rx):
    """Le bouton et le titre ont parfois le même texte : le plus bas est le bouton."""
    c.wait(rx)
    click(max((n for n in c.nodes() if re.search(rx, n[0])), key=lambda n: n[2][1])[2])


def hide_keyboard():
    if 'mInputShown=true' in c.sh('dumpsys input_method'):
        c.d.press('back')
        time.sleep(1)


def tab(name):
    """Revient à la racine, puis ouvre l'onglet du bas."""
    for _ in range(6):
        bar = [n for n in c.nodes() if re.search(f'^{name}', n[0]) and n[2][1] > c.d.window_size()[1] * 0.85]
        if bar:
            click(bar[-1][2])
            return
        c.d.press('back')
        time.sleep(1.5)
    raise AssertionError(f'onglet « {name} » introuvable')


def me(rx):
    """Ouvre une ligne de « Moi »."""
    tab('Moi')
    c.scroll_to(rx)
    # Une section porte parfois le même nom que sa ligne : la ligne est dessous.
    last(rx)
    time.sleep(1)


def cart_count():
    tab('Panier')
    time.sleep(3)
    m = re.search(r'(\d+) (?:article|produit)', c.text())
    return int(m.group(1)) if m else 0


def fresh_app():
    """App vidée ; l'effacement retire aussi les autorisations d'Android."""
    c.fresh()
    for perm in ('POST_NOTIFICATIONS', 'CAMERA', 'RECORD_AUDIO'):
        c.sh(f'pm grant {c.pkg} android.permission.{perm}')


def l1_signup():
    c.launch()
    c.tap('Continuer avec mon email', 90)
    time.sleep(2)
    if c.find('Pas de compte'):
        c.tap('Pas de compte')
        time.sleep(1)
    write(0, EMAIL)
    write(1, PASSWORD)
    write(2, PASSWORD + 'x')
    hide_keyboard()
    last('^Créer mon compte$')
    c.wait('deux mots de passe sont différents', 10)
    c.shot('mots_de_passe')
    click([n for n in c.nodes() if 'EditText' in n[1]][2][2])
    c.sh('input keyevent KEYCODE_MOVE_END')
    c.sh('input keyevent DEL')
    hide_keyboard()
    since = time.time()
    last('^Créer mon compte$')
    c.wait('Entre le code', 40)
    digits, waited = mailbox.code(TAG, since)
    write(0, digits)
    c.wait('Dernière étape', 40)
    write(0, 'Essivi')
    hide_keyboard()
    c.shot('derniere_etape')
    # Sur la carte, sans GPS : celui d'Android 14 simulé se fige (limite notée en spec 121).
    # « Utiliser ma position » est prouvé par places.py.
    c.tap('^Choisir sur la carte')
    time.sleep(8)
    write(0, 'tokoin')
    c.tap('^Tokoin', 20)
    c.wait('boutiques? livre', 25)
    c.shot('carte')
    c.tap('^Livrer ici')
    c.wait('Dernière étape', 15)
    c.scroll_to("J'accepte les conditions")
    last("^C'est parti$")
    time.sleep(3)
    assert not c.find('^Accueil'), 'entrée sans accepter les conditions'
    c.shot('conditions')
    b = c.scroll_to("J'accepte les conditions")
    c.d.click(b[0] + 40, (b[1] + b[3]) // 2)
    time.sleep(1)
    last("^C'est parti$")
    home = c.wait('^Accueil', 60)
    # Le mot de passe choisi doit rouvrir le compte : le code ne doit pas l'avoir effacé.
    Partner(EMAIL, PASSWORD)
    return f'code reçu en {waited} s, accueil en {home} s, mot de passe accepté'


def l3_photo():
    c.sh('mkdir -p /sdcard/Pictures')
    c.adb('push', 'essai/tomates.jpg', '/sdcard/Pictures/tomates.jpg')
    c.sh('am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/tomates.jpg')
    tab('Accueil')
    c.tap('^Cherche', 20)
    c.tap('Chercher en photo', 15)
    c.tap('Choisir dans la galerie', 15)
    time.sleep(5)
    c.shot('galerie')
    pick_first_photo()
    c.wait("D'après ta photo|Je n'ai pas reconnu", 60)
    assert not c.find("Je n'ai pas reconnu"), 'photo non reconnue'
    time.sleep(4)
    assert c.find('(?i)tomate'), 'aucune tomate proposée'


def pick_first_photo():
    grid = [n for n in c.nodes() if re.search('(?i)photo taken|Photo prise|Photo du', n[0])]
    assert grid, 'aucune photo dans la galerie'
    click(grid[0][2])
    time.sleep(2)
    if c.find('^(Done|OK|Add|Ajouter|Terminé)'):
        c.tap('^(Done|OK|Add|Ajouter|Terminé)')


def l4_compose():
    tab('Cuisine')
    c.tap('^Composer')
    c.tap('Une sauce gombo pour 4 personnes', 20)
    s = c.wait('Tout ajouter au panier|Je n.ai rien trouvé|ne répond pas', 90)
    assert c.find('Tout ajouter au panier'), c.text()[:200]
    c.shot('proposition')
    c.scroll_to('^Un de plus')
    c.tap('^Un de plus')
    c.scroll_to('Tout ajouter au panier')
    c.tap('Tout ajouter au panier')
    time.sleep(5)
    n = cart_count()
    assert n > 0, 'panier vide après « Tout ajouter »'
    return f'proposition en {s} s, {n} articles'


def l5_video():
    tab('Cuisine')
    c.tap('^Vidéos')
    c.wait("J'aime", 40)
    before = c.d.screenshot()
    time.sleep(3)
    after = c.d.screenshot()
    from PIL import ImageChops
    box = (0, 400, 560, 900)
    moved = ImageChops.difference(before.convert('L').crop(box), after.convert('L').crop(box)).getbbox()
    assert moved, "la vidéo n'avance pas"
    c.tap("J'aime")
    c.tap('Commenter|Commentaires')
    c.wait('Ajouter un commentaire', 15)
    write(0, f'Tres bonne recette {RUN}')
    c.tap('^Envoyer$')
    c.wait(f'Tres bonne recette {RUN}', 20)
    c.shot('commentaire')
    hide_keyboard()
    c.d.press('back')
    time.sleep(2)
    if c.find('^Garder|Enregistrer dans'):
        c.tap('^Garder|Enregistrer dans')
        time.sleep(3)
    # Toutes les vidéos n'ont pas de recette : on avance jusqu'à en trouver une.
    w, h = c.d.window_size()
    for _ in range(8):
        if c.find('Tout pour la recette|Dans cette vidéo'):
            break
        c.d.swipe(w * 0.5, h * 0.7, w * 0.5, h * 0.25, 0.2)
        time.sleep(4)
    c.tap('Tout pour la recette|Dans cette vidéo')
    time.sleep(4)
    c.shot('recette')
    c.tap(r'^Ajouter \d+ article|^Ajouter$')
    time.sleep(3)


def l6_story():
    tab('Accueil')
    for _ in range(3):
        c.d.swipe(300, 500, 300, 1200, 0.2)
    time.sleep(3)
    b = c.scroll_to('Statuts des boutiques', 4)
    c.d.click(b[0] + 70, (b[1] + b[3]) // 2)
    c.wait('^Fermer', 15)
    c.shot('statut')
    # Les statuts défilent seuls : après le dernier, l'accueil revient sans rien toucher.
    c.wait('^Accueil', 40)


def l7_studio():
    me('Créer et partager')
    if c.find('Ouvrir mon studio'):
        write(0, f'Essivi cuisine {RUN}')
        hide_keyboard()
        last('Ouvrir mon studio')
        time.sleep(4)
    c.tap('Nouveau post', 20)
    c.tap('Choisir dans la galerie', 15)
    time.sleep(4)
    pick_first_photo()
    time.sleep(6)
    write(0, f'Tomates du jour {RUN}')
    hide_keyboard()
    c.shot('post')
    c.scroll_to('^Publier$')
    last('^Publier$')
    c.wait(f'Tomates du jour {RUN}', 60)
    c.shot('mes_posts')
    c.tap('Afficher le menu')
    c.tap('^Archiver')
    time.sleep(4)
    assert not c.find(f'Tomates du jour {RUN}'), 'le post archivé reste affiché'


def l8_list():
    me('^Mes courses')
    c.tap('Nouvelle liste', 20)
    time.sleep(2)
    if c.find('Ma liste habituelle'):
        last('^Nouvelle liste')
        time.sleep(2)
    write(0, 'Courses du samedi')
    for item in ('tomates', 'riz', 'gombo'):
        hide_keyboard()
        c.scroll_to('Ajouter un article')
        fields = [n for n in c.nodes() if 'EditText' in n[1]]
        write(len(fields) - 1, item)
        last('^Ajouter$')
    hide_keyboard()
    c.scroll_to('Chaque semaine')
    c.tap('Chaque semaine')
    c.scroll_to('Premier rappel le')
    c.shot('liste')
    c.tap('Enregistrer la liste')
    c.wait('Courses du samedi', 20)
    c.wait('Prochain rappel', 10)
    c.shot('mes_listes')
    c.tap('^Composer')
    c.wait('Tout ajouter au panier', 90)


def l9_basket():
    before = cart_count()
    assert before > 0, 'panier vide au départ'
    c.tap("Plus d'actions")
    time.sleep(2)
    c.shot('actions_panier')
    c.tap('(?i)garder|enregistrer')
    write(0, 'Petit dejeuner')
    hide_keyboard()
    last('^Enregistrer$')
    c.wait('Panier gardé', 15)
    time.sleep(5)
    # Pas de bouton « Vider » : chaque article descend à zéro, comme le ferait la cliente.
    for _ in range(40):
        less = c.find('^Un de moins|^Retirer')
        if not less:
            break
        click(less[2])
    assert cart_count() == 0, "le panier n'est pas vide"
    me('^Mes courses')
    c.scroll_to('Petit dejeuner')
    c.tap('^Remettre')
    time.sleep(4)
    after = cart_count()
    assert after == before, f'{before} articles gardés, {after} remis'
    return f'{after} articles'


def l10_favorites():
    tab('Accueil')
    c.tap('Cherche', 20)
    time.sleep(2)
    write(0, 'tomates')
    c.sh('input keyevent ENTER')
    time.sleep(4)
    hide_keyboard()
    c.tap('^Tomates', 30)
    c.tap('Ajouter aux favoris', 20)
    c.wait('Retirer des favoris', 10)
    me('^Mes favoris')
    c.wait('Tomates', 20)
    c.shot('favoris')
    c.tap('Retirer des favoris|Tomates')
    time.sleep(3)
    if c.find('Retirer des favoris'):
        c.tap('Retirer des favoris')
        time.sleep(3)
    me('^Mes favoris')
    c.wait('Touche le cœur', 15)


def l21_me():
    tab('Moi')
    c.tap('Modifier mon prénom|^Modifier$')
    time.sleep(2)
    c.sh('input keyevent KEYCODE_MOVE_END')
    write(0, 'Ama')
    hide_keyboard()
    last('^Enregistrer$')
    c.wait('EssiviAma|AmaEssivi', 20)
    me('^Langue')
    c.tap('^English')
    c.wait('^Home', 20)
    c.shot('anglais')
    click(c.scroll_to('^Language'))
    c.tap('^Français')
    c.wait('^Accueil', 20)
    me('Aide et contact')
    c.tap('Nouvelle demande', 20) if c.find('Nouvelle demande') else None
    time.sleep(2)
    fields = [n for n in c.nodes() if 'EditText' in n[1]]
    write(len(fields) - 1, f'Question d essai {RUN}')
    hide_keyboard()
    last('^Envoyer$')
    c.wait(f'Demande envoyée|Question d essai {RUN}', 20)


def l23_reset():
    """Mot de passe oublié : code reçu par e-mail, nouveau mot de passe, ancien refusé."""
    me('Se déconnecter')
    c.wait('Découvrir sans compte', 30)
    c.tap('Continuer avec mon email')
    time.sleep(2)
    if c.find('Déjà un compte'):
        c.tap('Déjà un compte')
        time.sleep(1)
    write(0, EMAIL)
    hide_keyboard()
    since = time.time()
    c.tap('Mot de passe oublié')
    c.wait('Nouveau mot de passe', 20)
    digits, waited = mailbox.code(TAG, since)
    fresh = secrets.token_hex(8)
    print(f'::add-mask::{fresh}')
    write(0, digits)
    write(1, fresh)
    write(2, fresh)
    hide_keyboard()
    c.shot('nouveau_mot_de_passe')
    last('Enregistrer et entrer')
    c.wait('^Accueil', 40)
    me('Se déconnecter')
    c.login()
    c.wait('Email ou mot de passe incorrect', 20)
    trial.ACCOUNT['CLIENT_PASSWORD'] = fresh
    fresh_app()
    c.login()
    c.wait('^Accueil', 40)
    return f'code reçu en {waited} s'


def l22_delete():
    me('Supprimer mon compte')
    c.wait('Supprimer ton compte', 10)
    c.tap('Supprimer définitivement')
    c.wait('Découvrir sans compte', 40)
    c.login()
    c.wait('Email ou mot de passe incorrect', 20)


c.sh('svc wifi enable; svc data enable')
fresh_app()
if step('L1', 'Créer un compte avec e-mail et mot de passe', l1_signup, always=True):
    step('L3', 'Chercher par photo', l3_photo)
    step('L4', 'Composer un panier', l4_compose)
    step('L5', 'Vidéo : lire, aimer, commenter, ajouter', l5_video)
    step('L6', 'Statuts des boutiques', l6_story)
    step('L7', 'Studio : publier puis archiver', l7_studio)
    step('L8', 'Liste de courses avec rappel', l8_list)
    step('L9', 'Garder un panier puis le remettre', l9_basket)
    step('L10', 'Favoris', l10_favorites)
    step('L21', 'Prénom, langue, aide', l21_me)
    step('L23', 'Mot de passe oublié', l23_reset)
    step('L22', 'Supprimer son compte', l22_delete)
save_logs((c,))
slow = c.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
