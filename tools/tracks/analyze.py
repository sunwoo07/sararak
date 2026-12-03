"""manifest.csv와 음원 폴더를 읽어 tracks upsert SQL을 표준 출력으로 낸다.

사용: python tools/tracks/analyze.py <manifest.csv> <audio_dir> > seed.sql
음악만 librosa로 tempo, energy(RMS 평균), brightness(spectral centroid 평균)를 잰다.
"""
import csv
import re
import sys
from pathlib import Path

LICENSES = {"CC0", "CC BY"}  # NC 금지
MOODS = {"calm", "warm", "dreamy", "tense", "dark", "melancholy", "focus", "bright", "epic", "wonder"}
AMBIENTS = {"rain", "fireplace", "wind", "cafe", "birds", "crickets"}


def fail(line, msg):
    sys.exit(f"manifest {line}행: {msg}")


def sql(v):
    if v is None or v == "":
        return "null"
    if isinstance(v, (int, float)):
        return f"{v:.4f}"
    return "'" + str(v).replace("'", "''") + "'"


def validate(rows):
    for i, r in enumerate(rows, start=2):
        if not re.fullmatch(r"[A-Za-z0-9._-]+", r["file"]):
            fail(i, f"파일 이름 {r['file']!r}: 영문, 숫자, . _ - 만 (Storage URL용)")
        if not r["title"].strip():
            fail(i, "title이 비었다 (tracks.title은 not null)")
        if r["license"] not in LICENSES:
            fail(i, f"라이선스 {r['license']!r}는 쓸 수 없다 (CC0, CC BY만)")
        allowed = MOODS if r["kind"] == "music" else AMBIENTS if r["kind"] == "ambient" else None
        if allowed is None:
            fail(i, f"kind {r['kind']!r}는 music 또는 ambient")
        moods = [m for m in r["moods"].split(";") if m]
        bad = set(moods) - allowed
        if not moods or bad:
            fail(i, f"태그 {sorted(bad) or '없음'}는 {r['kind']}에 쓸 수 없다")
        r["moods"] = moods


def features(path):
    import librosa  # 검증만 할 때는 필요 없도록 여기서 읽는다

    y, sr = librosa.load(path, sr=22050, mono=True)
    tempo, _ = librosa.beat.beat_track(y=y, sr=sr)
    return (
        float(tempo[0] if hasattr(tempo, "__len__") else tempo),
        float(librosa.feature.rms(y=y).mean()),
        float(librosa.feature.spectral_centroid(y=y, sr=sr).mean()),
    )


def main(manifest, audio_dir):
    with open(manifest, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    validate(rows)
    for r in rows:
        path = Path(audio_dir) / r["file"]
        if not path.is_file():
            sys.exit(f"파일 없음: {path}")
        tempo = energy = brightness = None
        if r["kind"] == "music":
            tempo, energy, brightness = features(path)
        moods = "array[" + ",".join(sql(m) for m in r["moods"]) + "]::text[]"
        cols = [r["kind"], r["title"], r["artist"], f"{r['kind']}/{r['file']}", r["license"],
                r["source_url"], r["cover_url"], tempo, energy, brightness]
        print(
            "insert into public.tracks (kind, title, artist, storage_path, license, source_url, cover_url,"
            " tempo, energy, brightness, moods) values ("
            + ", ".join(sql(c) for c in cols) + f", {moods})"
            " on conflict (storage_path) do update set title = excluded.title, artist = excluded.artist,"
            " license = excluded.license, source_url = excluded.source_url, cover_url = excluded.cover_url,"
            " tempo = excluded.tempo, energy = excluded.energy, brightness = excluded.brightness,"
            " moods = excluded.moods;"
        )


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
