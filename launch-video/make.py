"""Render the four launch videos and mix the music. Run from launch-video/: .venv/Scripts/python make.py [short-wide ...]

Music: "Clockwork" by Soularflair, CC BY 4.0 (CREDITS.md). 83.35 BPM, beat zero at 0.1378 s.
Each cut fits the track to the film on a beat: one edit, then the track's own ending, faded.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "vendor" / "cinetic" / "skills" / "cinetic-studio" / "scripts"))
sys.argv, args = [sys.argv[0]], sys.argv[1:]
import film  # noqa: E402
import stage as st  # noqa: E402

MUSIC = str(HERE / "audio" / "clockwork.mp3")
BEAT, ZERO = 60 / 83.35, 0.1378


def beat(n):
    return ZERO + BEAT * n


# (cut, tall, source beat where the edit happens, beats to move: negative repeats, positive skips ahead)
PLAN = {
    "short-wide": ("short", False, 28, 39),
    "short-tall": ("short", True, 14, 81),
    "full-wide": ("full", False, 56, -7),
    "full-tall": ("full", True, 28, 52),
}


def make(name, height=None):
    cut, tall, at, move = PLAN[name]
    film.CUT = cut
    _, seconds = film.timeline(tall)
    out = HERE / "out"
    picture, final = out / f"picture-{name}.mp4", out / f"FindMyWork-{name}.mp4"
    for f in (picture, final):
        if f.exists():
            f.unlink()
    film.movie(picture, tall, height or (1920 if tall else 1080), samples=2)
    edit_frame = round(beat(at) * film.FPS)
    bed = st.music_cut(MUSIC, [(0, 0.0), (edit_frame, beat(at + move))], seconds=seconds, fps=film.FPS)
    report = st.finish(str(picture), str(final), seconds, film.FPS, bed=bed, fade=1.2, log=str(out / f"cues-{name}.json"))
    print(name, seconds, "s", {k: report[k] for k in ("true_peak_dbtp", "trim_db", "attempts") if k in report})


if __name__ == "__main__":
    for n in args or list(PLAN):
        make(n)
