# profile_r2t.py
# Run read2tree with cProfile (all functions) and line_profiler (hotspots),
# without touching the read2tree source in your conda env.

import os, sys, io
import cProfile, pstats

DO_CP = os.environ.get("CP", "1") == "1"             # cProfile on by default
DO_LP = os.environ.get("LP", "1") == "1"             # line_profiler on by default
LP_ADD_MODULE = os.environ.get("LP_ADD_MODULE", "")  # e.g., "read2tree.Mapper"
LP_FUNCS = os.environ.get("LP_FUNCS", "")            # comma list e.g. "_build_consensus_seq_v2,_post_process_read_mapping"
LP_OUT = os.environ.get("LP_OUT", "r2t_lineprof.lprof")
CP_OUT = os.environ.get("CP_OUT", "r2t_cprofile.prof")
TOP_N   = int(os.environ.get("CP_TOPN", "40"))       # how many functions to print

# Import the app entrypoint
from read2tree.main import main as r2t_main

# Build a line_profiler if requested
lp = None
if DO_LP:
    from line_profiler import LineProfiler
    lp = LineProfiler()

    # Option A: add a whole module (careful: heavy; use on small test)
    if LP_ADD_MODULE:
        try:
            mod = __import__(LP_ADD_MODULE, fromlist=['*'])
            lp.add_module(mod)
        except Exception as e:
            print(f"[WARN] add_module({LP_ADD_MODULE}) failed: {e}", file=sys.stderr)

    # Option B: add specific functions by name from read2tree.Mapper
    if LP_FUNCS:
        try:
            from read2tree import Mapper as _M
            for name in [n.strip() for n in LP_FUNCS.split(",") if n.strip()]:
                fn = getattr(_M, name, None)
                if fn:
                    lp.add_function(fn)
                else:
                    print(f"[WARN] Could not find function Mapper.{name}", file=sys.stderr)
        except Exception as e:
            print(f"[WARN] add_function(s) failed: {e}", file=sys.stderr)

def call_main(target):
    argv = sys.argv[1:]
    exe  = sys.argv[0]
    # Prefer the 2-arg signature; fall back gracefully
    try:
        return target(argv, exe)
    except TypeError:
        try:
            return target(argv)      # some builds use main(argv=None)
        except TypeError:
            return target()          # last resort
        

def run():
    # Wrap main with line_profiler if enabled
    target = r2t_main
    if lp:
        target = lp(r2t_main)

    if DO_CP:
        pr = cProfile.Profile()
        pr.enable()
        call_main(target)      # read2tree.main will parse sys.argv from this wrapper invocation
        pr.disable()

        # Save raw stats for snakeviz/qcachegrind etc.
        pr.dump_stats(CP_OUT)

        # Print top offenders by total time and cumulative time
        buf = io.StringIO()
        ps = pstats.Stats(pr, stream=buf).strip_dirs()
        print("\n=== cProfile: top by tottime ===")
        ps.sort_stats("tottime").print_stats(TOP_N)
        print(buf.getvalue())

        buf = io.StringIO()
        ps = pstats.Stats(pr, stream=buf).strip_dirs()
        print("\n=== cProfile: top by cumtime ===")
        ps.sort_stats("cumtime").print_stats(TOP_N)
        print(buf.getvalue())
    else:
        call_main(wrapped)

    if lp:
        # Save + print line-by-line stats
        lp.dump_stats(LP_OUT)
        print(f"\n=== line_profiler (saved to {LP_OUT}) ===")
        lp.print_stats(stripzeros=True)

if __name__ == "__main__":
    run()
