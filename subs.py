#!/usr/bin/env python3
"""subs.py - transcript (.final.txt) + CTC timing (.ctc.tsv) -> subtitles (.srt) + table (.subs.tsv)
Standard library only (Python 3 on macOS/Linux/Windows). Matches subs.ps1 logic.
usage: python3 subs.py <x.final.txt> <x.ctc.tsv> [--out <x.srt>] [--max-chars 18] [--no-speaker]
"""
import argparse, math, os, re, sys

def is_letter(ch: str) -> bool:
    return ch.isalnum()

def fmt_ts(sec: float) -> str:
    ms = int(round(sec * 1000.0))
    h = ms // 3600000
    m = (ms % 3600000) // 60000
    s = (ms % 60000) // 1000
    return f"{h:02d}:{m:02d}:{s:02d},{ms % 1000:03d}"

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("final")
    ap.add_argument("ctc")
    ap.add_argument("--out", default="")
    ap.add_argument("--max-chars", type=int, default=18)
    ap.add_argument("--no-speaker", action="store_true")
    args = ap.parse_args()

    out_path = args.out
    if not out_path:
        base = re.sub(r"\.final\.txt$", "", args.final)
        out_path = base + ".srt"

    ctc_chars = []
    prev_id = -1
    with open(args.ctc, encoding="utf-8") as fp:
        for line in fp:
            line = line.rstrip("\r\n")
            if line.startswith("frame"):
                continue
            f = line.split("\t")
            if len(f) < 5:
                continue
            tid = int(f[1])
            tok = f[2]
            if tok == "<b>":
                prev_id = -1
                continue
            if tid == prev_id:
                continue
            prev_id = tid
            t = float(f[4]) * 0.04
            for ch in tok:
                if is_letter(ch):
                    ctc_chars.append((ch, t))
    if not ctc_chars:
        raise SystemExit(f"no characters in {args.ctc}")

    raw = open(args.final, encoding="utf-8").read().strip()
    cols = raw.split("\t")
    text = cols[-1]
    text = re.sub(r"[\x00-\x08\x0b-\x1f]", " ", text)

    units = []
    spk = ""
    pi = -1
    para_t = []
    for para in text.split("||"):
        if not para.strip():
            continue
        pi += 1
        mm = re.match(r"^\s*(\d{1,3}):(\d{2})\s", para)
        para_t.append(int(mm.group(1)) * 60 + int(mm.group(2)) if mm else -1.0)
        p = re.sub(r"^\s*\d{1,3}:\d{2}\s+", "", para)
        for ln in p.split("|"):
            for part in re.split(r"(\[[^\[\]]{1,12}\d+\])", ln):
                if re.match(r"^\[[^\[\]]{1,12}\d+\]$", part):
                    spk = part.strip("[]")
                    continue
                s = re.sub(r"\s+", " ", part).strip()
                if not s:
                    continue
                cur = ""
                for w in s.split(" "):
                    if cur and len(cur) + 1 + len(w) > args.max_chars:
                        units.append({"spk": spk, "text": cur, "p": pi, "t0": -1.0, "t1": -1.0, "hit": 0})
                        cur = w
                    elif not cur:
                        cur = w
                    else:
                        cur = f"{cur} {w}"
                if cur:
                    units.append({"spk": spk, "text": cur, "p": pi, "t0": -1.0, "t1": -1.0, "hit": 0})

    for p_idx in range(pi + 1):
        lo = para_t[p_idx] - 1.0 if para_t[p_idx] >= 0 else 0.0
        hi = para_t[p_idx + 1] + 2.0 if (p_idx + 1 <= pi and para_t[p_idx + 1] >= 0) else 1e9
        C = [x for x in ctc_chars if lo <= x[1] < hi]
        F = []
        for u in units:
            if u["p"] != p_idx:
                continue
            for ch in u["text"]:
                if is_letter(ch):
                    F.append((ch, u))
        a, b = len(F), len(C)
        if a == 0 or b == 0:
            continue
        D = [[0] * (b + 1) for _ in range(a + 1)]
        for i in range(a - 1, -1, -1):
            fc = F[i][0]
            Di = D[i]
            Di1 = D[i + 1]
            for j in range(b - 1, -1, -1):
                if fc == C[j][0]:
                    Di[j] = Di1[j + 1] + 1
                else:
                    x, y = Di1[j], Di[j + 1]
                    Di[j] = x if x >= y else y
        i = j = 0
        while i < a and j < b:
            if F[i][0] == C[j][0]:
                u = F[i][1]
                t = C[j][1]
                if u["hit"] == 0:
                    u["t0"] = t
                u["t1"] = t
                u["hit"] += 1
                i += 1
                j += 1
            elif D[i + 1][j] >= D[i][j + 1]:
                i += 1
            else:
                j += 1
        for u in units:
            if u["p"] == p_idx and u["hit"] == 0 and para_t[p_idx] >= 0 and u["t0"] < 0:
                u["t0"] = float(para_t[p_idx])
                u["t1"] = u["t0"]

    last = 0.0
    for u in units:
        if u["t0"] < 0:
            u["t0"] = u["t1"] = last
        if u["t0"] < last:
            u["t0"] = last
        if u["t1"] < u["t0"]:
            u["t1"] = u["t0"]
        last = u["t0"]

    srt_lines = []
    tsv_lines = ["start\tend\tspeaker\ttext\tmatched_letters"]
    for idx, u in enumerate(units):
        n = sum(1 for ch in u["text"] if is_letter(ch))
        t1 = u["t1"]
        if t1 - u["t0"] > 0.5 * n + 1.5:
            t1 = u["t0"] + 0.25 * n
        end = t1 + 0.6
        if end < u["t0"] + 0.3:
            end = u["t0"] + 0.3
        if idx + 1 < len(units) and end > units[idx + 1]["t0"] and units[idx + 1]["t0"] > u["t0"]:
            end = units[idx + 1]["t0"]
        label = u["text"] if (args.no_speaker or not u["spk"]) else f"[{u['spk']}] {u['text']}"
        srt_lines.extend([str(idx + 1), f"{fmt_ts(u['t0'])} --> {fmt_ts(end)}", label, ""])
        tsv_lines.append(f"{u['t0']:.2f}\t{end:.2f}\t{u['spk']}\t{u['text']}\t{u['hit']}")

    with open(out_path, "w", encoding="utf-8", newline="\n") as fp:
        fp.write("\n".join(srt_lines) + "\n")
    tsv_path = os.path.splitext(out_path)[0] + ".subs.tsv"
    with open(tsv_path, "w", encoding="utf-8", newline="\n") as fp:
        fp.write("\n".join(tsv_lines) + "\n")
    letters = sum(sum(1 for ch in u["text"] if is_letter(ch)) for u in units)
    hits = sum(u["hit"] for u in units)
    print(f"subtitles: {out_path}  ({len(units)} cues, letters timed {hits}/{letters})")
    print(f"table    : {tsv_path}")

if __name__ == "__main__":
    main()
