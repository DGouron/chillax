"""Lit QuestieDB_Forever.toc (métadonnées base64 + CBOR) et renvoie quêtes / PNJ décodés."""
import base64, os, pickle, re, struct
from pathlib import Path

WOW_DIR = Path(os.environ.get(
    "WOW_FOREVER_DIR",
    Path.home() / "Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_",
))
QUESTIE_DB_DIR = WOW_DIR / "Interface/AddOns/QuestieDB"
TOC = QUESTIE_DB_DIR / "QuestieDB_Forever.toc"
CACHE = Path(__file__).with_name("qdb3.pickle")  # v3 : champs découpés (7-1, 7-2) lus


def cbor(data, i=0):
    ib = data[i]
    i += 1
    major, info = ib >> 5, ib & 31

    def arg(info, i):
        if info < 24:
            return info, i
        n = {24: 1, 25: 2, 26: 4, 27: 8}[info]
        return int.from_bytes(data[i:i + n], "big"), i + n

    if major == 7:
        if info == 20: return False, i
        if info == 21: return True, i
        if info in (22, 23): return None, i
        if info == 25: return struct.unpack(">e", data[i:i + 2])[0], i + 2
        if info == 26: return struct.unpack(">f", data[i:i + 4])[0], i + 4
        if info == 27: return struct.unpack(">d", data[i:i + 8])[0], i + 8
        raise ValueError(f"simple {info}")
    val, i = arg(info, i)
    if major == 0: return val, i
    if major == 1: return -1 - val, i
    if major == 2: return data[i:i + val], i + val
    if major == 3: return data[i:i + val].decode("utf-8", "replace"), i + val
    if major == 4:
        out = []
        for _ in range(val):
            v, i = cbor(data, i)
            out.append(v)
        return out, i
    if major == 5:
        out = {}
        for _ in range(val):
            k, i = cbor(data, i)
            v, i = cbor(data, i)
            out[k] = v
        return out, i
    if major == 6:
        return cbor(data, i)
    raise ValueError(major)


def decode(b64):
    v, _ = cbor(base64.b64decode(b64))
    return v


def load():
    if CACHE.exists():
        return pickle.loads(CACHE.read_bytes())
    raw = {}
    pat = re.compile(r"^## X-(Quest|Npc|Object|Item)-(\d+)-([\w-]+): (.*)$")
    for line in TOC.open(encoding="utf-8"):
        m = pat.match(line.rstrip("\n"))
        if m:
            kind, eid, field, val = m.groups()
            raw.setdefault(kind, {}).setdefault(int(eid), {})[field] = val
    db = {"_rawfields": {}}
    for kind, ents in raw.items():
        out = {}
        for eid, fields in ents.items():
            rec = {}
            for f, v in fields.items():
                db["_rawfields"].setdefault(kind, set()).add(re.sub(r"\d", "#", f))
                if f == "S":
                    try:
                        for k2, v2 in decode(v).items():
                            rec.setdefault(int(k2), v2)
                    except Exception as e:  # noqa: BLE001
                        rec["S_ERR"] = str(e)
                    continue
                if not f.isdigit():
                    continue
                if re.fullmatch(r"~\d+~", v):
                    n = int(v.strip("~"))
                    parts = [fields.get(f"{f}-{k}") for k in range(1, n + 1)]
                    if None in parts:
                        rec[int(f)] = ("CHUNK?", v, sorted(fields))
                        continue
                    v = "".join(parts)
                try:
                    rec[int(f)] = decode(v)
                except Exception as e:  # noqa: BLE001
                    rec[int(f)] = ("ERR", str(e))
            out[eid] = rec
        db[kind] = out
    CACHE.write_bytes(pickle.dumps(db))
    return db


if __name__ == "__main__":
    db = load()
    for k, v in db.items():
        print(k, len(v))
    print(db["_rawfields"])
    for qid in (2, 345, 95772):
        print(qid, db["Quest"].get(qid))
