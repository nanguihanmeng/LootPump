"""Build the configurable rings from the upstream Loot Pump animation archive."""

import argparse
from io import BytesIO
from pathlib import Path
from struct import Struct
import subprocess
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "baseline/workshop-2208128427/anim/loot_pump.zip"
UPSTREAM = "1b56e5681fb403fba72ee94742e237f963c3550d:anim/loot_pump.zip"
HEADER = Struct("<4s5I")
UINT = Struct("<I")
CLIP = Struct("<BIfI")
FRAME = Struct("<4fI")
ELEMENT = Struct("<III7f")


def add_scaled_placers(data):
    stream = BytesIO(data)
    magic, version, elements, frames, events, clips = HEADER.unpack(stream.read(HEADER.size))
    assert (magic, version) == (b"ANIM", 4)
    new_clips = {ratio: BytesIO() for ratio in (25, 33, 67, 75)}
    extra_elements = extra_frames = 0
    found = False
    for _ in range(clips):
        name_size, = UINT.unpack(stream.read(UINT.size))
        name = stream.read(name_size)
        clip = stream.read(CLIP.size)
        _, _, _, frame_count = CLIP.unpack(clip)
        is_placer = name == b"placer"
        if is_placer:
            found = True
            for ratio, output in new_clips.items():
                new_name = f"placer_{ratio}".encode("ascii")
                output.write(UINT.pack(len(new_name)) + new_name + clip)
            extra_frames += frame_count

        for _ in range(frame_count):
            frame = stream.read(FRAME.size)
            event_count = FRAME.unpack(frame)[-1]
            frame_events = stream.read(UINT.size * event_count)
            count, = UINT.unpack(stream.read(UINT.size))
            element_data = stream.read(ELEMENT.size * count)
            if not is_placer:
                continue

            assert not event_count and count == 12
            parts = list(ELEMENT.iter_unpack(element_data))
            extra_elements += count
            for ratio, output in new_clips.items():
                output.write(frame + frame_events + UINT.pack(count))
                for part in parts:
                    symbol, index, layer, a, b, c, d, x, y, z = part
                    radius = (a * a + b * b) ** 0.5
                    assert min(abs(radius - 0.5), abs(radius - 1)) < 0.001
                    if radius < 0.75:
                        scale = ratio / 50
                        part = (symbol, index, layer, a * scale, b * scale, c * scale, d * scale,
                                x * scale, y * scale, z)
                    output.write(ELEMENT.pack(*part))

    assert found
    end = stream.tell()
    additions = b"".join(clip.getvalue() for clip in new_clips.values())
    count = len(new_clips)
    return (HEADER.pack(magic, version, elements + extra_elements * count,
                        frames + extra_frames * count, events, clips + count)
            + data[HEADER.size:end] + additions + data[end:])


def build_archive(source):
    result = BytesIO()
    with ZipFile(BytesIO(source)) as original, ZipFile(result, "w") as revised:
        for member in original.infolist():
            data = original.read(member.filename)
            if member.filename == "anim.bin":
                data = add_scaled_placers(data)
            revised.writestr(member, data)
    return result.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, help="Original Loot Pump anim/loot_pump.zip")
    parser.add_argument("--output", type=Path, default=(ROOT / "mod/anim/loot_pump.zip"
                        if SOURCE.is_file() else ROOT / "anim/loot_pump.zip"))
    parser.add_argument("--write", action="store_true", help="Write the archive instead of checking it")
    args = parser.parse_args()
    source = args.source or (SOURCE if SOURCE.is_file() else None)
    data = (source.read_bytes() if source is not None else
            subprocess.check_output(["git", "show", UPSTREAM], cwd=ROOT))
    archive = build_archive(data)
    if args.write:
        args.output.write_bytes(archive)
    elif args.output.read_bytes() != archive:
        parser.exit(1, f"Animation archive differs from regenerated output: {args.output}\n")
    print(f"Animation archive {'written' if args.write else 'matches regenerated output'}: {args.output}")


if __name__ == "__main__":
    main()
