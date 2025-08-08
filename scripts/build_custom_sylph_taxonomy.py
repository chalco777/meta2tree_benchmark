#!/usr/bin/env python3
import argparse, os, sys, subprocess, csv, shutil
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor, as_completed

RANK_KEYS = [
    ("Superkingdom name","d__"), ("Phylum name","p__"), ("Class name","c__"),
    ("Order name","o__"), ("Family name","f__"), ("Genus name","g__"),
    ("Species name","s__"),
]

def need(tool):
    if shutil.which(tool) is None:
        sys.exit(f"[ERROR] Missing on PATH: {tool}")

def run(cmd, inp=None):
    try:
        p = subprocess.run(cmd, input=inp, capture_output=True, check=True)
        return p.stdout
    except subprocess.CalledProcessError as e:
        s = e.stderr.decode(errors="ignore") if isinstance(e.stderr, (bytes,bytearray)) else str(e.stderr)
        raise RuntimeError(f"Command failed: {' '.join(cmd)}\n{s}")

def find_reports(root: Path):
    return sorted(root.rglob("ncbi_dataset/data/assembly_data_report.jsonl"))

def acc_tax_from_report(report: Path):
    out = run(["dataformat","tsv","genome","--inputfile",str(report),
               "--fields","accession,tax-id"])
    pairs, rdr = [], csv.reader(out.decode().splitlines(), delimiter="\t")
    header = next(rdr, None)
    if not header: return pairs
    i_acc, i_tax = header.index("accession"), header.index("tax-id")
    for row in rdr:
        acc, tax = row[i_acc].strip(), row[i_tax].strip()
        if acc and tax: pairs.append((acc,tax))
    return pairs

def fetch_lineage(taxid: str):
    j = run(["datasets","summary","taxonomy","taxon",taxid,"--as-json-lines"])
    tsv = run(["dataformat","tsv","taxonomy","--template","tax-summary"], inp=j)
    rdr = csv.reader(tsv.decode().splitlines(), delimiter="\t")
    header = next(rdr, None); row = next(rdr, None)
    if not header or not row: return {}
    return {k:v for k,v in zip(header,row)}

def lineage_string(row):
    parts=[]
    for key,prefix in RANK_KEYS:
        v=(row.get(key) or "").strip()
        if v: parts.append(f"{prefix}{v}")
    return ";".join(parts)

def main():
    ap = argparse.ArgumentParser(description="Build Sylph taxonomy.tsv")
    ap.add_argument("--reports-root", required=True, type=Path)
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--threads", type=int, default=8)
    ap.add_argument("--cache", type=Path, default=None)
    ap.add_argument("--verbose", action="store_true")
    a = ap.parse_args()

    for t in ("datasets","dataformat"): need(t)

    reps = find_reports(a.reports_root)
    if not reps: sys.exit(f"[ERROR] No reports under: {a.reports_root}")

    if a.verbose: print(f"[INFO] Reports: {len(reps)}", file=sys.stderr)

    acc2tax = {}
    for r in reps:
        for acc,tax in acc_tax_from_report(r):
            acc2tax.setdefault(acc,tax)

    taxids = sorted(set(acc2tax.values()))
    if a.verbose: print(f"[INFO] Unique taxids: {len(taxids)}", file=sys.stderr)

    # load cache if provided
    taxid2row={}
    if a.cache and a.cache.exists():
        if a.verbose: print(f"[INFO] Loading cache {a.cache}", file=sys.stderr)
        with a.cache.open() as f:
            rdr = csv.reader(f, delimiter="\t")
            hdr = next(rdr, None)
            for row in rdr:
                if not row: continue
                t=row[0]
                taxid2row[t] = {
                    "Superkingdom name": row[1] if len(row)>1 else "",
                    "Phylum name":       row[2] if len(row)>2 else "",
                    "Class name":        row[3] if len(row)>3 else "",
                    "Order name":        row[4] if len(row)>4 else "",
                    "Family name":       row[5] if len(row)>5 else "",
                    "Genus name":        row[6] if len(row)>6 else "",
                    "Species name":      row[7] if len(row)>7 else "",
                }

    todo=[t for t in taxids if t not in taxid2row]
    if a.verbose: print(f"[INFO] Fetching {len(todo)} taxids ...", file=sys.stderr)

    def task(t):
        try: return t, fetch_lineage(t)
        except Exception as e:
            print(f"[WARN] taxid {t} failed: {e}", file=sys.stderr)
            return t, {}

    with ThreadPoolExecutor(max_workers=max(1,a.threads)) as ex:
        for fut in as_completed([ex.submit(task,t) for t in todo]):
            t,row = fut.result(); taxid2row[t]=row

    if a.cache:
        a.cache.parent.mkdir(parents=True, exist_ok=True)
        with a.cache.open("w", newline="") as f:
            w=csv.writer(f, delimiter="\t")
            w.writerow(["Taxid","Domain","Phylum","Class","Order","Family","Genus","Species"])
            for t in sorted(taxid2row):
                r=taxid2row[t]
                w.writerow([
                    t,
                    r.get("Superkingdom name",""), r.get("Phylum name",""),
                    r.get("Class name",""), r.get("Order name",""),
                    r.get("Family name",""), r.get("Genus name",""),
                    r.get("Species name",""),
                ])

    rows=[]
    for acc in sorted(acc2tax):
        lin = lineage_string(taxid2row.get(acc2tax[acc], {}))
        if lin: rows.append((acc,lin))
    if not rows: sys.exit("[ERROR] No lineage rows produced.")

    a.out.parent.mkdir(parents=True, exist_ok=True)
    with a.out.open("w", newline="") as f:
        w=csv.writer(f, delimiter="\t")
        for acc,lin in rows: w.writerow([acc,lin])

    if a.verbose: print(f"[OK] Wrote {a.out}  (rows: {len(rows)})", file=sys.stderr)

if __name__=="__main__":
    main()
