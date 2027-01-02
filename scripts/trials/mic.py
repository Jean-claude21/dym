"""Une phrase dite au micro du téléphone simulé (voix de synthèse jouée dans un micro virtuel)."""
import subprocess


def say(name):
    subprocess.run(['paplay', '--device=micro', f'scripts/trials/voix/{name}.wav'], check=True, timeout=30)
