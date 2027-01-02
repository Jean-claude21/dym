"""Cliente (spec 122) : L2, chercher à la voix. La phrase est entendue par le micro du téléphone simulé."""
import sys
import time

import mic
from hands import Hands
from phone import report, run_step, save_logs

c = Hands('client')


def l2_voice():
    c.tab('Accueil')
    c.tap('^Chercher à la voix', 20)
    c.wait("Je t'écoute", 20)
    time.sleep(1)
    mic.say('gombo')
    time.sleep(1)
    c.shot('ecoute')
    c.tap("^J'ai fini")
    c.wait('Tu as dit', 40)
    c.shot('entendu')
    assert c.find('(?i)gombo'), 'phrase mal entendue'
    c.last('^Chercher$')
    time.sleep(6)
    c.shot('resultats')
    assert c.find('(?i)gombo.*F CFA'), 'aucun gombo proposé'


try:
    c.sh('svc wifi enable; svc data enable')
    c.adb('emu', 'avd', 'hostmicon')
    c.fresh()
    c.sh(f'pm grant {c.pkg} android.permission.RECORD_AUDIO')
    c.sh(f'pm grant {c.pkg} android.permission.POST_NOTIFICATIONS')
    c.login()
    c.wait('^Accueil', 40)
    run_step((c,), 'L2', 'Chercher à la voix', l2_voice)
finally:
    save_logs((c,))
slow = c.frozen()
print('Blocages :', slow or 'aucun')
sys.exit(report() or bool(slow))
