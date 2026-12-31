import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
REGISTRY = json.loads((ROOT / "modules_registry.json").read_text(encoding="utf-8"))
OUT_FILE = ROOT / "dist" / "script_readable.luau"

def main():
    OUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    parts = [
        "-- uwurhub readable build (isolated, standard Luau)\n",
        "local Modules = { cache = {} }\n\n",
    ]
    for entry in REGISTRY:
        mod_name = entry["name"]
        mod_path = ROOT / entry["path"]
        body = mod_path.read_text(encoding="utf-8").strip()
        parts.append(f"-- [{mod_name}] {entry['path']}\n")
        parts.append("do\n\tlocal function __mod()\n")
        for line in body.splitlines():
            parts.append(("\t\t" + line if line else "") + "\n")
        parts.append("\tend\n")
        parts.append(f"\tModules.{mod_name} = function()\n")
        parts.append(f"\t\tlocal cached = Modules.cache.{mod_name}\n")
        parts.append("\t\tif not cached then\n")
        parts.append("\t\t\tcached = { value = __mod() }\n")
        parts.append(f"\t\t\tModules.cache.{mod_name} = cached\n")
        parts.append("\t\tend\n")
        parts.append("\t\treturn cached.value\n")
        parts.append("\tend\nend\n\n")

    entry_code = (ROOT / "src" / "entry.luau").read_text(encoding="utf-8").strip()
    parts.append("-- [ENTRY]\n")
    parts.append(entry_code + "\n")

    OUT_FILE.write_text("".join(parts), encoding="utf-8")
    print(f"Built {OUT_FILE} ({OUT_FILE.stat().st_size} bytes, {len(REGISTRY)} modules)")

if __name__ == "__main__":
    main()
