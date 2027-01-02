"""Admin web pilotée dans Chromium : Flutter n'expose ses textes qu'une fois l'accessibilité ouverte."""
import re
import time

from playwright.sync_api import sync_playwright

from phone import ACCOUNT, OUT, hide


class Admin:
    who = 'admin'

    def __init__(self, url='http://localhost:5558'):
        self.pw = sync_playwright().start()
        self.browser = self.pw.chromium.launch(args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader'])
        self.page = self.browser.new_context(viewport={'width': 1440, 'height': 900}, locale='fr-FR').new_page()
        self.page.goto(url, wait_until='load')
        self._semantics()

    def _semantics(self):
        self.page.wait_for_selector('flt-semantics-placeholder', state='attached', timeout=90000)
        self.page.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(2)

    def nodes(self):
        return self.page.evaluate("""() => [...document.querySelectorAll('flt-semantics,flt-semantics input')]
          .map(e => { const r = e.getBoundingClientRect();
            const own = [...e.childNodes].filter(n => n.nodeType === 3 || n.nodeName === 'SPAN')
              .map(n => n.textContent).join(' ');
            return [((e.getAttribute('aria-label') || '') + ' ' + own).trim(), r.x, r.y, r.width, r.height]; })
          .filter(n => n[0] && n[3] > 0)""")

    def text(self):
        return ' ¦ '.join(n[0] for n in self.nodes())

    def find(self, rx):
        hits = [n for n in self.nodes() if re.search(rx, n[0], re.M)]
        return min(hits, key=lambda n: n[3] * n[4]) if hits else None

    def wait(self, rx, secs=30):
        t0 = time.time()
        while time.time() - t0 < secs:
            if self.find(rx):
                return round(time.time() - t0, 1)
            time.sleep(0.5)
        raise AssertionError(f'admin : « {rx} » absent après {secs} s')

    def tap(self, rx, secs=30):
        self.wait(rx, secs)
        time.sleep(0.6)
        _, x, y, w, h = self.find(rx)
        self.page.mouse.click(x + w / 2, y + h / 2)
        time.sleep(1.5)

    def menu(self, label):
        """Entrée de la barre de gauche, et non le même mot dans la page."""
        entry = lambda: next((n for n in self.nodes() if n[0].startswith(label) and n[1] + n[3] < 260 and n[4] < 60), None)
        if not entry():  # une fenêtre restée ouverte cache le menu
            self.page.keyboard.press('Escape')
            time.sleep(1.5)
        _, x, y, w, h = entry()
        self.page.mouse.click(x + w / 2, y + h / 2)
        time.sleep(2)

    def login(self):
        if self.find('J.ai un mot de passe'):
            self.tap('J.ai un mot de passe')
        for index, key in enumerate(('ADMIN_EMAIL', 'ADMIN_PASSWORD')):
            self.page.locator('flt-semantics input').nth(index).click()
            time.sleep(0.5)
            self.page.keyboard.type(ACCOUNT[key], delay=15)
        self.tap('^Se connecter$')
        self.wait('Tableau de bord', 60)

    def reload(self):
        self.page.reload(wait_until='load')
        self._semantics()

    def shot(self, name):
        try:
            self.page.screenshot(path=f'{OUT}/{name}_admin.png')
            with open(f'{OUT}/{name}_admin.txt', 'w') as f:
                f.write(hide('\n'.join(n[0] for n in self.nodes())))
        except Exception as e:
            print('capture admin', name, e)

    def close(self):
        self.browser.close()
        self.pw.stop()
