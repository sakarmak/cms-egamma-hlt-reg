#https://egamma-regression.readthedocs.io/en/latest/GetHLTConfig.html#setup
#https://twiki.cern.ch/twiki/bin/viewauth/CMS/EGMHLTRun3RecommendationForPAG
#----------------------------------------
#Setup egamma regression packages 
#----------------------------------------
egamma_ntuples_patch="$PWD/patches/EGammaNtuples-gensim.patch"
if [ ! -f "$egamma_ntuples_patch" ]; then
    echo "Run source setWorkflow.sh from the cms-egamma-hlt-reg directory." >&2
    return 1
fi
export SCRAM_ARCH=el9_amd64_gcc13

cmsrel CMSSW_16_1_0_pre2 || return 1
cd CMSSW_16_1_0_pre2/src || return 1

#cmsrel CMSSW_14_0_9 # For GenSim
#cd CMSSW_14_0_9/src # For GenSim

cmsenv || return 1
git cms-init || return 1

git cms-merge-topic Sam-Harper:EGHLTCustomisation_1230pre6 || return 1
mkdir EgRegresNtuples || return 1
cd EgRegresNtuples || return 1
git clone https://github.com/mnmat/EGammaNtuples.git || return 1
# Keep the checkout aligned with the companion patch.
git -C EGammaNtuples checkout 7c3618429387634914f699811913e75c69e6e4d1 || return 1
git -C EGammaNtuples apply --check "$egamma_ntuples_patch" || return 1
git -C EGammaNtuples apply "$egamma_ntuples_patch" || return 1
scram b -j 8 || return 1
cd ..

git clone -b Run3_2023_mmatthew_CMSSW_13_1_0 https://github.com/mnmat/EgRegresTrainerLegacy.git 
cd EgRegresTrainerLegacy
gmake RegressionTrainerExe -j 8
gmake RegressionApplierExe -j 8
gmake RegressionApplier_newExe -j 8
