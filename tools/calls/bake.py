"""Render species voices in taxon order from Sound recordings, ready for random access.

Run roster.gd first. Requires numpy, scipy and soundfile with MP3 write support.
"""
from pathlib import Path
import hashlib
from concurrent.futures import ProcessPoolExecutor
import io
import json
import math
import os
import struct

os.environ["OPENBLAS_NUM_THREADS"] = "1"
import numpy as np
from scipy import signal
import soundfile as sf

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"
RATE = 24000
# The first layer is an air-sac or syrinx sound, the second adds the throat texture.
# Near relatives keep a common primary colour. Each animal has its own movement
# in pitch, formants, pulse rate, breath, attack and register.
PALETTES = {
    "fernback": ("crest_short coo coo_2", "whirr grunt chirp"),
    "duskrunner": ("croak rasp rasp_2", "burr snarl hiss"),
    "thornwall": ("snort snort_2 burr", "low gurgle grunt_2"),
    "longshade": ("crest_low trumpet low", "bellow low grunt"),
    "tidejaw": ("burr bubble gurgle", "low snarl bark"),
    "palecrest": ("croak screech rasp_2", "whirr twitter squawk"),
    "gloomfang": ("burr yowl croak", "bubble hiss snarl"),
    "skyrake": ("croak squawk whirr", "cheep twitter gull"),
    "nestrobber": ("whirr chirp_2 cheep", "twitter coo squawk"),
    "mirehorn": ("bellow snort crest_low", "low grunt_2 burr"),
    "bellower": ("crest_fall crest_low bellow_2", "crest_short coo trumpet"),
    "rotback": ("burr croak snarl_2", "low rasp bark"),
    "ashstrider": ("whirr croak chirp", "cheep coo twitter"),
    "old_king": ("king", "low"),
}
# Relative onset, length, starting/ending pitch and loudness of each syllable.
PHRASES = {
    "alarm": [(0,.18,1.32,1.55,1),(.245,.16,1.38,1.58,.9),(.47,.24,1.50,1.12,1)],
    "separation": [(0,.71,.91,1.38,1),(.89,.34,1.30,1.06,.8)],
    "courtship": [(0,.25,.83,1.02,.75),(.30,.26,1,1.16,.9),(.63,.54,1.14,.87,1)],
    "territory": [(0,.93,1.02,.63,1)],
    "feeding": [(0,.19,.97,.78,.9),(.31,.16,.91,.76,.8)],
    "offspring": [(0,.14,1.42,1.77,1),(.20,.16,1.60,1.74,.85),(.58,.20,1.78,1.46,.92)],
}
SOURCE = {}

def seed(k):
    return int.from_bytes(hashlib.blake2s(str(k).encode(),digest_size=4).digest(), "little")

def source(name):
    if name not in SOURCE:
        p = HERE / "samples" / (name + ".wav")
        if not p.exists():
            p = GAME / "audio/effects" / (name + ".wav")
        x, rate = sf.read(p)
        if x.ndim == 2:
            x = x.mean(axis=1)
        x = signal.resample_poly(x, RATE, rate)
        active = np.flatnonzero(np.abs(x) > np.max(np.abs(x))*.035)
        x = x[max(0,active[0]-120):active[-1]+128]
        SOURCE[name] = x / np.sqrt(np.mean(x*x))
    return SOURCE[name]

def layer(x, index):
    # Reflect before the quiet tail to sustain a short sample without a jump.
    extent = len(x)-2
    u = extent-np.abs(index % (extent*2) - extent)
    ix = u.astype(np.int32)
    return x[ix]+(x[ix+1]-x[ix])*(u-ix)

def render(row):
    key, (taxon, group, clade, family, length) = row
    rng = np.random.default_rng(seed(taxon))
    primary, texture = (names.split() for names in PALETTES[group])
    a = source(primary[seed(family) % len(primary)])
    b = source(rng.choice(texture))
    voice = np.clip((3.5 / length)**.19,.68,1.55) * rng.uniform(.83,1.18)
    if clade == "bird": voice *= .84
    pace = rng.uniform(.88,1.09) * np.clip((length/3.2)**.13,.72,1.36)
    blend = rng.uniform(.19,.50)
    ratio = rng.uniform(.72,1.32)
    tremor = rng.uniform(4.0,16)
    shake = rng.uniform(.012,.062)
    center = np.clip(voice*rng.uniform(370,2450),140,4200)
    formant = signal.iirpeak(center, rng.uniform(1.2,4.5), fs=RATE)
    clips = []
    for meaning, phrase in PHRASES.items():
        wave = np.zeros(round((max(o+d for o,d,*_ in phrase)*pace+.025)*RATE))
        for onset, duration, start, end, gain in phrase:
            n = round(duration*pace*RATE)
            t = np.arange(n)/RATE
            u = t/t[-1]
            contour = start+(end-start)*u + .085*np.sin(u*np.pi)
            pulse = np.sin(2*np.pi*(t*tremor+onset))
            pos = np.cumsum(voice*contour*(1+shake*pulse)*rng.uniform(.96,1.04))
            shift = rng.uniform(.01,.21)
            y = layer(a, pos+shift*len(a)) + blend*layer(b, pos*ratio+shift*len(b))
            y += .78*signal.lfilter(*formant,y)
            y *= 1.0+(.35 if meaning=="courtship" else .13)*pulse
            env = np.minimum(1, t/(.012 if meaning=="alarm" else .033))*np.minimum(1,(1-u)*5)
            y *= np.sin(env*np.pi/2)**2
            i = round(onset*pace*RATE)
            wave[i:i+n] += gain*y/max(np.sqrt(np.mean(y*y)),1e-5)
        wave = np.tanh(.23*wave)
        wave *= .76/max(abs(wave))
        buf = io.BytesIO()
        sf.write(buf, wave, RATE, format="MP3", compression_level=.52)
        buf.seek(0)
        verify, sr = sf.read(buf)
        assert sr == RATE and .19 < len(verify)/sr < 2.25 and .014 < np.std(verify) < .5, (key,meaning)
        clips.append(buf.getvalue())
    return key, clips

if __name__ == "__main__":
    roster = json.loads((GAME/".godot/call-roster.json").read_text())
    index, audio, unique = {}, bytearray(), set()
    with ProcessPoolExecutor(5) as pool:
        for key, clips in pool.map(render, sorted(roster.items()), chunksize=12):
            ix = [len(audio)]
            for clip in clips:
                unique.add(hashlib.sha256(clip).digest())
                audio += clip
                ix.append(len(audio))
            index[key] = ix
    assert len(unique) == len(roster)*len(PHRASES)
    header = json.dumps(index, separators=(",",":")).encode()
    with (GAME/"audio/cretaceous.calls").open("wb") as f:
        f.write(b"FSC1" + struct.pack("<I", len(header)) + header + audio)
    print(len(roster), "species,", len(unique), "distinct calls verified,", len(audio), "bytes")
