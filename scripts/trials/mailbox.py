"""Boîte de réception des essais (testmail) : adresses jetables et lecture des codes à 6 chiffres."""
import json
import os
import re
import time
import urllib.parse
import urllib.request

_ENV = dict(pair.split('=', 1) for pair in os.environ.get('TESTMAIL', '').split() if '=' in pair)
_KEY, _SPACE = _ENV.get('KEY', ''), _ENV.get('NAMESPACE', '')
for _value in (_KEY, _SPACE):
    if _value:
        print(f'::add-mask::{_value}')


def address(tag):
    assert _KEY and _SPACE, 'secret TESTMAIL absent'
    return f'{_SPACE}.{tag}@inbox.testmail.app'


def code(tag, since, secs=90):
    """Dernier code reçu après [since] (secondes) : (code, attente)."""
    start = time.time()
    while time.time() - start < secs:
        query = urllib.parse.urlencode({'apikey': _KEY, 'namespace': _SPACE, 'tag': tag,
                                        'timestamp_from': int(since * 1000) - 2000})
        try:
            with urllib.request.urlopen(f'https://api.testmail.app/api/json?{query}', timeout=30) as answer:
                mails = json.load(answer).get('emails') or []
        except (OSError, ValueError):  # jamais l'adresse appelée dans le journal : elle porte la clé
            mails = []
        for mail in sorted(mails, key=lambda m: m.get('timestamp', 0), reverse=True):
            body = mail.get('text') or re.sub('<[^>]+>', ' ', mail.get('html') or '')
            # L'adresse jetable peut contenir six chiffres de suite : elle n'est pas le code.
            body = re.sub(r'\S+@\S+', ' ', body).replace(tag, ' ')
            found = re.search(r'(?<!\d)\d{6}(?!\d)', body)
            if found:
                return found[0], round(time.time() - start, 1)
        time.sleep(3)
    raise AssertionError(f'aucun code reçu par e-mail en {secs} s')
