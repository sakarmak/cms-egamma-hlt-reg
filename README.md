# cms-egamma-hlt-reg

This repo provides tools to setup and run the phase2 egamma regression for Spring24 samples.
For GEN-SIM input, see [GEN-SIM input](#gen-sim-input-ticl-v4-and-v5) below.
Before starting, make sure to set your preferred working directory in:
- `run_workflow.py`
- `setup_htcondor.py``
- `merge.py`
 

### Setup Environment

Activate your existing CMSSW area with `cmsenv`, then run setup from this repository.

```
source setWorkflow.sh
```

### Test workflow

Running the following will go through the entire workflow, rerunning the HLT and running the regression on 20 samples. Make sure this works before moving on to larger sample productions

```
python3 runWorkflow.py
```

### Large sample production using HTCondor

#### Setup HTCondor

The following will setup the scripts necessary to rerun the hlt menu on htcondor. It will take the files produced in the previous step and reformat them to input larger datasets. It does this by adding input arguments to the config files, i.e. 'evts'(number of events to process by single node),'skip' (from which event to start processing for single node),'ptype' (type of gen particle that created the SC), and 'file'. 

```
cd htcondor_sample_production/
python3 setup_htcondor.py
```

The input variables mentioned above are provided with the help of a queue. To create the queue, use:

```
python3 fillQueue_Spring24.py
```
Move the queue into the folder containing the htcondor scripts, "Spring24" when following this tutorial.

```
mv files.txt Spring24
```

#### Run HTCondor

To run the htcondor, you must make the grid proxy available to the computing nodes. Otherwise you cannot access files via xrootd. Do the following before running htcondor scripts.

```
export X509_USER_PROXY=~/.gridProxy
voms-proxy-init --rfc --voms cms -valid 192:00
```

Finally, you can send the jobs to htcondor via:

```
cd Spring24
condor_submit condor.sub
```

Make sure that the settings in the condor.sub file are appropriate with respect to duration, how many jobs you want to start simultaneously etc. It is recommended to start with a low event and file count, i.e. 1 file and a couple of events only, and test htcondor using the `espresso` setting for duration to limit computing resources.

#### Prepare output files for BDT

To prepare the output data as input to the BDT, merge the individual files into a training and test sample, using:

```
python3 merge.py
```

#### Apply regression only

The BDT can be trained on the samples using

```
python3 run_Workflow --reg_only
``` 

### GEN-SIM input (TICL v4 and v5)

Use **CMSSW_16_1_0_pre2** (`el9_amd64_gcc13`) with this repository inside its `src`
directory. Setup applies the ntuplizer patch and builds in that same CMSSW area.
This mode produces ntuples: DIGI runs once, then HLT runs for both TICL versions.

```bash
source /cvmfs/cms.cern.ch/cmsset_default.sh
export SCRAM_ARCH=el9_amd64_gcc13
cd /path/to/CMSSW_16_1_0_pre2/src
cmsenv
cd cms-egamma-hlt-reg
source setWorkflow.sh --ntuples-only

export X509_USER_PROXY="$HOME/.gridProxy"
voms-proxy-init --voms cms --valid 168:00 --out "$X509_USER_PROXY"
CONFIG=gensim_config.py  # Use gensim_photon_config.py for photons.
python3 runWorkflow.py --gen_sim --config "$CONFIG" --ticl v4 v5 \
  --n 20 --work_dir gensim_test
```

The config files contain the dataset, pileup, conditions, Condor resources and EOS
endpoint. After the local test succeeds, prepare and submit a new farm:

```bash
python3 runWorkflow.py --gen_sim --config "$CONFIG" --ticl v4 v5 \
  --condor Farm_GenSim --cmssw_dir "$CMSSW_BASE/src" \
  --proxy "$X509_USER_PROXY" \
  --output_dir /eos/cms/store/group/GROUP/USER/egamma_gensim \
  --events_per_job 100 --total_events 1000
(cd Farm_GenSim && condor_submit condor.sub)
```

Replace the EOS path and use separate farm/output directories for electrons and
photons. Set `--total_events -1` for the full dataset. Workers use the same compiled
CMSSW and local scratch; outputs go to `v4/output_INDEX.root` and
`v5/output_INDEX.root` under the EOS directory, with diagnostics in `Farm_GenSim/logs/`.
