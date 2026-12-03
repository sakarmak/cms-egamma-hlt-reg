#https://egamma-regression.readthedocs.io/en/latest/GetHLTConfig.html#setup
#https://twiki.cern.ch/twiki/bin/viewauth/CMS/EGMHLTRun3RecommendationForPAG
#----------------------------------------
#Setup egamma regression packages 
#----------------------------------------
case "${1:-}" in
    ""|--ntuples-only) ;;
    *) echo "Usage: source setWorkflow.sh [--ntuples-only]" >&2; return 1 ;;
esac
egamma_workflow_dir="$PWD"
egamma_ntuples_patch="$egamma_workflow_dir/patches/EGammaNtuples-gensim.patch"
if [ ! -f "$egamma_ntuples_patch" ]; then
    echo "Run source setWorkflow.sh from the cms-egamma-hlt-reg directory." >&2
    return 1
fi
python3 - <<'PY' || return 1
import os
import runpy

cfg = runpy.run_path("gensim_config.py")["CONFIG"]
if (not os.environ.get("CMSSW_BASE") or
        os.environ.get("CMSSW_VERSION") != cfg["cmssw"] or
        os.environ.get("SCRAM_ARCH") != cfg["scram_arch"]):
    raise SystemExit(f"Run cmsenv in an existing {cfg['cmssw']} ({cfg['scram_arch']}) before setup.")
print("Installing into " + os.environ["CMSSW_BASE"])
PY
cd "$CMSSW_BASE/src" || return 1
if [ ! -e .git ]; then
    # cms-init clones into src, which already contains this framework.
    (
        egamma_git_init=$(mktemp -d "$CMSSW_BASE/.egamma-git-init.XXXXXX") || exit 1
        trap 'rm -rf -- "$egamma_git_init"' EXIT
        CMSSW_BASE="$egamma_git_init" git cms-init --upstream-only || exit 1
        python3 - "$egamma_git_init/src" "$CMSSW_BASE/src" <<'PY'
from pathlib import Path
import shutil
import sys

source, target = map(Path, sys.argv[1:])
# Install metadata last so an interrupted file move can be retried.
for entry in sorted(source.iterdir(), key=lambda path: path.name == ".git"):
    destination = target / entry.name
    if not destination.exists() and not destination.is_symlink():
        shutil.move(str(entry), str(destination))
PY
    ) || return 1
fi
if [ ! -f HLTrigger/Configuration/python/customizeHLTforEGamma.py ]; then
    git cms-merge-topic Sam-Harper:EGHLTCustomisation_1230pre6 || return 1
fi
mkdir -p EgRegresNtuples || return 1
egamma_ntuples_dir="$CMSSW_BASE/src/EgRegresNtuples/EGammaNtuples"
egamma_ntuples_revision=7c3618429387634914f699811913e75c69e6e4d1
if [ ! -e "$egamma_ntuples_dir" ]; then
    git clone https://github.com/mnmat/EGammaNtuples.git "$egamma_ntuples_dir" || return 1
    git -C "$egamma_ntuples_dir" checkout "$egamma_ntuples_revision" || return 1
fi
# Keep the checkout aligned with the companion patch.
if [ "$(git -C "$egamma_ntuples_dir" rev-parse HEAD)" != "$egamma_ntuples_revision" ]; then
    echo "Expected EGammaNtuples at $egamma_ntuples_revision; inspect the existing checkout." >&2
    return 1
fi
if git -C "$egamma_ntuples_dir" apply --reverse --check "$egamma_ntuples_patch" 2>/dev/null; then
    echo "EGammaNtuples companion patch is already applied."
else
    git -C "$egamma_ntuples_dir" apply --check "$egamma_ntuples_patch" || return 1
    git -C "$egamma_ntuples_dir" apply "$egamma_ntuples_patch" || return 1
fi
scram b -j 8 || return 1

if [ "${1:-}" != --ntuples-only ]; then
    if [ ! -e EgRegresTrainerLegacy ]; then
        git clone -b Run3_2023_mmatthew_CMSSW_13_1_0 https://github.com/mnmat/EgRegresTrainerLegacy.git || return 1
    fi
    cd EgRegresTrainerLegacy || return 1
    gmake RegressionTrainerExe -j 8 || return 1
    gmake RegressionApplierExe -j 8 || return 1
    gmake RegressionApplier_newExe -j 8 || return 1
fi
cd "$egamma_workflow_dir" || return 1
python3 -c 'from gensimWorkflow import check_cmssw; from gensim_config import CONFIG; print("Ready: " + str(check_cmssw(CONFIG)))' || return 1
