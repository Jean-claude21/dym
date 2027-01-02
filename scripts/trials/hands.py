"""Gestes communs aux essais : toucher, écrire, changer d'onglet, ouvrir une ligne."""
import re
import time

from phone import Phone


class Hands(Phone):
    def click(self, b):
        self.d.click((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
        time.sleep(1.5)

    def last(self, rx, secs=25):
        """Un titre et son bouton ont parfois le même texte : le plus bas est le bouton."""
        self.wait(rx, secs)
        self.click(max((n for n in self.nodes() if re.search(rx, n[0])), key=lambda n: n[2][1])[2])

    def fresh_start(self):
        """Relance l'app sans perdre la session."""
        self.sh(f'am force-stop {self.pkg}')
        self.launch()
        self.wait('^(Boutique|Accueil|Missions)', 60)
        time.sleep(3)

    def fields(self):
        return [n for n in self.nodes() if 'EditText' in n[1]]

    def write(self, index, text, clear=False):
        """Écrit dans le champ [index], puis range le clavier, qui cache souvent le bouton."""
        index = index if index >= 0 else len(self.fields()) + index
        if clear:
            self.click(self.fields()[index][2])
            self.sh('input keyevent KEYCODE_MOVE_END')
            self.sh('input keyevent ' + ' '.join(['67'] * 30))
        self.type(index, str(text).replace(' ', '%s'))
        if 'mInputShown=true' in self.sh('dumpsys input_method'):
            self.d.press('back')
            time.sleep(1)

    def tab(self, name):
        """Revient à la racine, puis ouvre l'onglet du bas."""
        for _ in range(6):
            bar = [n for n in self.nodes() if re.search(f'^{name}', n[0]) and n[2][1] > self.d.window_size()[1] * 0.85]
            if bar:
                return self.click(bar[-1][2])
            self.d.press('back')
            time.sleep(1.5)
        raise AssertionError(f'{self.who} : onglet « {name} » introuvable')

    def row(self, tab, rx):
        """Ouvre la ligne [rx] de l'onglet [tab]."""
        self.tab(tab)
        self.scroll_to(rx)
        self.last(rx)
        time.sleep(1)

    def first_photo(self):
        grid = [n for n in self.nodes() if re.search('(?i)(photo|video) taken|(photo|vidéo) (prise|du)', n[0])]
        assert grid, 'galerie vide'
        self.click(grid[0][2])
        time.sleep(2)
        if self.find('^(Done|OK|Add|Ajouter|Terminé)'):
            self.tap('^(Done|OK|Add|Ajouter|Terminé)')
