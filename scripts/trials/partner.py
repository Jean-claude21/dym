"""L'autre personne d'un essai (vendeuse, proche, admin) : elle agit par le vrai serveur, sans téléphone."""
import json
import os
import time
import urllib.error
import urllib.request

_ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
with open(os.path.join(_ROOT, 'config', 'staging.json'), encoding='utf-8') as _file:
    _CONFIG = json.load(_file)


def _call(url, body=None, headers=None):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(url, data, {'content-type': 'application/json', 'origin': 'http://localhost',
                                                 'user-agent': 'dym-trial', **(headers or {})})
    try:
        with urllib.request.urlopen(request, timeout=40) as answer:
            text = answer.read()
            return json.loads(text) if text else None, answer.headers
    except urllib.error.HTTPError as error:
        # Jamais l'en-tête : il porte le jeton.
        raise AssertionError(f'{url.rsplit("/", 1)[-1]} {error.code} {error.read()[:200]!r}') from None


class Partner:
    def __init__(self, email, password):
        self._login = (email, password)
        self._sign_in()

    def _sign_in(self):
        email, password = self._login
        body, headers = _call(f'{_CONFIG["DYM_AUTH_URL"]}/sign-in/email', {'email': email, 'password': password})
        self.id = body['user']['id']
        cookies = '; '.join(c.split(';')[0] for c in headers.get_all('set-cookie') or [])
        token, _ = _call(f'{_CONFIG["DYM_AUTH_URL"]}/token', headers={'cookie': cookies})
        self._headers = {'authorization': f'Bearer {token["token"]}'}

    def rpc(self, name, **params):
        """Appelle une règle du serveur avec les droits de cette personne."""
        return self._send(f'{_CONFIG["DYM_DATA_API_URL"]}/rpc/{name}', params)

    def api(self, path, **body):
        """Geste de l'admin, par le même chemin que son application."""
        return self._send(f'{_CONFIG["DYM_FUNCTIONS_URL"].rstrip("/")}{path}', body)

    def store_status(self, store, status, reason):
        """Un essai interrompu a pu laisser la boutique dans l'état voulu."""
        try:
            self.api(f'/v1/admin/stores/{store}/status', status=status, reason=reason)
        except AssertionError as error:
            if 'store_status_unchanged' not in str(error):
                raise

    def _send(self, url, body):
        try:
            return _call(url, body, self._headers)[0]
        except AssertionError as error:
            if ' 401 ' in str(error):  # un long essai dépasse la durée du jeton
                self._sign_in()
            elif 'no fn-node available' in str(error):  # refusé avant d'atteindre le serveur : rien n'a été fait
                time.sleep(15)
            else:
                raise
            return _call(url, body, self._headers)[0]
