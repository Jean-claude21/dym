"""Une phrase dite au micro du téléphone simulé : le son est injecté par l'émulateur lui-même."""
import time
import wave

import emulator_controller_pb2 as pb
import emulator_controller_pb2_grpc as rpc
import grpc

BLOCK = 0.03


def prepare(phone):
    print('micro :', phone.adb('emu', 'avd', 'hostmicon').strip(), flush=True)


def say(name):
    """Envoie la phrase au rythme de la voix, entourée d'un court silence."""
    with wave.open(f'scripts/trials/voix/{name}.wav') as sound:
        rate, size = sound.getframerate(), int(sound.getframerate() * BLOCK)
        assert (sound.getnchannels(), sound.getsampwidth()) == (1, 2), 'attendu : mono, 16 bits'
        voice = sound.readframes(sound.getnframes())
    quiet = bytes(rate)
    data = quiet + voice + quiet
    kind = pb.AudioFormat(samplingRate=rate, channels=pb.AudioFormat.Mono, format=pb.AudioFormat.AUD_FMT_S16)

    def packets():
        for start in range(0, len(data), size * 2):
            yield pb.AudioPacket(format=kind, timestamp=int(time.time() * 1e6), audio=data[start:start + size * 2])
            time.sleep(BLOCK * 0.9)

    with grpc.insecure_channel('localhost:8554') as channel:
        rpc.EmulatorControllerStub(channel).injectAudio(packets(), timeout=60)
    print(f'micro : {name} dit en {len(data) / rate / 2:.1f} s', flush=True)
