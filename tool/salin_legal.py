#!/usr/bin/env python3
"""Salin isi /privasi dan /syarat dari website ke assets/legal/*.json.

Website adalah sumber teksnya. Jalankan lagi setiap teks di sana berubah:

    python3 tool/salin_legal.py http://localhost:3111
    python3 tool/salin_legal.py https://rextra.io --periksa   # hanya membandingkan
"""
import json
import re
import sys
import urllib.request
from html.parser import HTMLParser
from pathlib import Path

TUJUAN = Path(__file__).resolve().parent.parent / "assets" / "legal"
BLOK = {"p", "h3", "li", "dt", "dd"}


class Pembaca(HTMLParser):
    """Mengambil isi <main class="legal">: judul, pembuka, Intinya, dan bagian."""

    def __init__(self):
        super().__init__()
        self.jejak = []
        self.blok = None
        self.judul = ""
        self.berlaku = []
        self.pembuka = []
        self.intinya = []
        self.bagian = []

    def handle_starttag(self, tag, attrs):
        if tag in {"br", "img", "link", "meta", "input", "path"}:
            return
        a = dict(attrs)
        self.jejak.append((tag, a))
        if tag == "section" and a.get("id"):
            self.bagian.append({"id": a["id"], "judul": "", "isi": []})
        if tag in BLOK and self._di("main"):
            self.blok = {"jenis": tag, "teks": []}

    def handle_endtag(self, tag):
        while self.jejak:
            t, _ = self.jejak.pop()
            if t == tag:
                break
        if self.blok and tag == self.blok["jenis"]:
            self._simpan(self.blok)
            self.blok = None

    def handle_data(self, data):
        if not self._di("main") or self._di("nav"):
            return
        # Teks untuk pembaca layar di web, misalnya "(buka di tab baru)".
        if any("sr-only" in (a.get("class") or "") for _, a in self.jejak):
            return
        if self._di("h1"):
            self.judul += data
        elif self._di("h2") and self.bagian:
            self.bagian[-1]["judul"] += data
        elif self.blok is not None:
            potong = {"t": re.sub(r"\s+", " ", data)}
            if self._di("b"):
                potong["tebal"] = True
            if self._di("mark"):
                potong["kosong"] = True
            tautan = next((a["href"] for t, a in reversed(self.jejak) if t == "a"), None)
            if tautan:
                potong["ke"] = tautan
            self.blok["teks"].append(potong)

    def _di(self, tag):
        return any(t == tag for t, _ in self.jejak)

    def _simpan(self, blok):
        teks = rapikan(blok["teks"])
        if not teks or self._di("nav"):
            return
        if self._di("header"):
            self.berlaku = teks
        elif any(a.get("class") == "summary" for _, a in self.jejak):
            self.intinya.append("".join(p["t"] for p in teks))
        elif not self.bagian:
            self.pembuka = teks
        else:
            self.bagian[-1]["isi"].append({"jenis": blok["jenis"], "teks": teks})


def rapikan(potongan):
    """Gabungkan potongan berurutan yang gayanya sama."""
    hasil = []
    for p in potongan:
        gaya = {k: v for k, v in p.items() if k != "t"}
        if hasil and {k: v for k, v in hasil[-1].items() if k != "t"} == gaya:
            hasil[-1]["t"] += p["t"]
        else:
            hasil.append(dict(p))
    if hasil:
        hasil[0]["t"] = hasil[0]["t"].lstrip()
        hasil[-1]["t"] = hasil[-1]["t"].rstrip()
    return [p for p in hasil if p["t"]]


def ambil(situs, nama):
    with urllib.request.urlopen(f"{situs.rstrip('/')}/{nama}", timeout=30) as r:
        baca = Pembaca()
        baca.feed(r.read().decode())
    if not (baca.judul and baca.pembuka and baca.intinya and baca.bagian):
        sys.exit(f"/{nama}: susunan halamannya tidak dikenali")
    return {
        "judul": baca.judul,
        "berlaku": baca.berlaku,
        "pembuka": baca.pembuka,
        "intinya": baca.intinya,
        "bagian": baca.bagian,
    }


def main():
    periksa = "--periksa" in sys.argv
    situs = next((a for a in sys.argv[1:] if not a.startswith("--")), None)
    if not situs:
        sys.exit(__doc__)
    beda = False
    for nama in ("privasi", "syarat"):
        berkas = TUJUAN / f"{nama}.json"
        teks = json.dumps(ambil(situs, nama), ensure_ascii=False, indent=1) + "\n"
        sama = berkas.exists() and berkas.read_text() == teks
        print(f"{nama}: {'sama' if sama else 'berbeda'}")
        beda |= not sama
        if not periksa:
            berkas.write_text(teks)
    if periksa and beda:
        sys.exit(1)


if __name__ == "__main__":
    main()
