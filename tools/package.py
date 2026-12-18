"""Create a reproducible UE4SS ZIP using an explicit list of distributable files."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
MOD = ROOT / "mod" / "ManorLordsDragon"
FILES = (
    "enabled.txt",
    "Scripts/main.lua",
    "Scripts/wyrm/config.lua",
    "Scripts/wyrm/encounter.lua",
    "Scripts/wyrm/mask.lua",
    "Scripts/wyrm/visual.lua",
    "Scripts/wyrm/world.lua",
)


def main():
    output = ROOT / "dist" / "ManorLordsDragon.zip"
    output.parent.mkdir(exist_ok=True)
    payload = {f"{MOD.name}/{name}": (MOD / name).read_bytes() for name in FILES}
    with ZipFile(output, "w") as archive:
        for name, content in payload.items():
            entry = ZipInfo(name)
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, content, compress_type=ZIP_DEFLATED)
    with ZipFile(output) as archive:
        if archive.testzip() or set(archive.namelist()) != set(payload):
            raise RuntimeError("ZIP verification failed")
    print(f"Created {output} ({len(payload)} files)")


if __name__ == "__main__":
    main()
