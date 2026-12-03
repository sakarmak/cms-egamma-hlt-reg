#!/usr/bin/env bash
# Run the farm's worker locally; do not source this script.
set -eo pipefail

if [ "$#" -lt 1 ] || [ "$#" -gt 4 ]; then
    echo "Usage: bash benchmark_egamma_worker.sh FARM [EVENTS1=50] [EVENTS2=100] [PROC=0]" >&2
    exit 2
fi

farm=$(cd "$1" && pwd -P)
n1=${2:-50}
n2=${3:-100}
proc=${4:-0}
for number in "$n1" "$n2" "$proc"; do
    if [[ ! "$number" =~ ^(0|[1-9][0-9]*)$ ]]; then
        echo "Event counts and PROC must be nonnegative decimal integers." >&2
        exit 2
    fi
done
if (( n1 < 1 || n2 <= n1 )); then
    echo "Require 0 < EVENTS1 < EVENTS2." >&2
    exit 2
fi
for file in worker.sh gensimWorkflow.py gensim_config.py files.txt condor.sub; do
    test -s "$farm/$file"
done
if ! read -r input events skip index seed < <(sed -n "$((proc + 1))p" "$farm/files.txt"); then
    echo "No manifest row for PROC=$proc." >&2
    exit 2
fi
if (( n2 > events )); then
    echo "Selected job has only $events events. Use smaller test counts or a production farm." >&2
    exit 2
fi
if ! /usr/bin/time --version >/dev/null 2>&1; then
    echo "Run on lxplus/Linux with GNU /usr/bin/time." >&2
    exit 2
fi

bench=$(mktemp -d "${TMPDIR:-/tmp}/egamma_worker_bench.XXXXXX")
printf 'Farm: %s\nJob index: %s\nProduction events: %s\nResults: %s\n' "$farm" "$index" "$events" "$bench"
awk '/^(request_cpus|request_memory|request_disk|\+JobFlavour)[[:space:]]*=/' "$farm/condor.sub"
printf 'events\tseconds\tmax_rss_kib\tdisk_kib\n' > "$bench/measurements.tsv"

for n in "$n1" "$n2"; do
    run_dir="$bench/n$n"
    mkdir "$run_dir"
    cp "$farm/gensimWorkflow.py" "$farm/gensim_config.py" "$run_dir/"
    # Only stage-out is removed from the temporary worker copy.
    sed '/^xrdcp /d' "$farm/worker.sh" > "$run_dir/worker.sh"
    printf '\nRunning %s events. Follow %s/worker.log and %s/work/*.log\n' "$n" "$run_dir" "$run_dir"
    set +e
    (
        cd "$run_dir"
        export _CONDOR_SCRATCH_DIR="$run_dir"
        LC_ALL=C /usr/bin/time -f '%e %M' -o timing.txt \
            bash ./worker.sh "$input" "$n" "$skip" "$index" "$seed" \
            > worker.log 2>&1
    )
    worker_rc=$?
    set -e
    if [ "$worker_rc" -ne 0 ]; then
        echo "Worker failed with exit code $worker_rc; no runtime estimate will be reported." >&2
        tail -n 60 "$run_dir/worker.log" >&2
        echo "Inspect $run_dir/work/*.log for the cmsRun error." >&2
        exit "$worker_rc"
    fi
    test -s "$run_dir/work/output_v4.root"
    test -s "$run_dir/work/output_v5.root"
    read -r seconds max_rss < "$run_dir/timing.txt"
    disk_kib=$(du -sk "$run_dir/work" | awk '{print $1}')
    printf '%s\t%s\t%s\t%s\n' "$n" "$seconds" "$max_rss" "$disk_kib" >> "$bench/measurements.tsv"
    printf 'Completed: %s events, %s seconds, %s KiB max RSS, %s KiB final scratch\n' "$n" "$seconds" "$max_rss" "$disk_kib"
done

python3 - "$bench/measurements.tsv" "$events" <<'PY' | tee "$bench/estimate.txt"
import csv
import sys

with open(sys.argv[1]) as stream:
    rows = [{k: float(v) for k, v in row.items()} for row in csv.DictReader(stream, delimiter="\t")]
a, b = rows
target = int(sys.argv[2])
rate = (b["seconds"] - a["seconds"]) / (b["events"] - a["events"])
proportional = b["seconds"] * target / b["events"]
print(f"\nEstimate for the selected production job: {target} events")
print(f"Proportional wall time: {proportional / 3600:.2f} hours")
if rate > 0:
    estimate = b["seconds"] + (target - b["events"]) * rate
    print(f"Two-point wall time:    {estimate / 3600:.2f} hours ({rate:.3f} incremental seconds/event)")
else:
    print("Two-point timing is unstable; use larger samples before choosing a job size.")
disk_gib = b["disk_kib"] * target / b["events"] / (1024 ** 2)
print(f"Proportional final scratch: {disk_gib:.2f} GiB")
print(f"Observed maximum RSS: {max(row['max_rss_kib'] for row in rows) / (1024 ** 2):.2f} GiB")
print("Approximate projections, not confidence bounds. EOS upload is excluded.")
print("Final scratch is not a peak-disk measurement; full-run memory may be higher.")
print("Warm caches, input variation and worker hardware can change the production runtime.")
PY

printf '\nMeasurements and logs retained in %s\n' "$bench"
