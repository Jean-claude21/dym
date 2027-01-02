"""Une phrase dite au micro du téléphone simulé (voix de synthèse jouée dans un micro virtuel)."""
import subprocess


def _show(*command):
    done = subprocess.run(command, capture_output=True, text=True, timeout=20)
    print('micro :', ' '.join(command), '->', (done.stdout + done.stderr).strip()[:600], flush=True)


def prepare(phone):
    """Relie le micro du téléphone simulé au micro virtuel."""
    print('micro :', phone.adb('emu', 'avd', 'hostmicon').strip(), flush=True)


def say(name):
    # Qui écoute le micro virtuel ? Une ligne par application qui enregistre.
    _show('pactl', 'list', 'short', 'source-outputs')
    _show('pactl', 'list', 'short', 'sources')
    subprocess.run(['paplay', '--device=micro', f'scripts/trials/voix/{name}.wav'], check=True, timeout=30)
