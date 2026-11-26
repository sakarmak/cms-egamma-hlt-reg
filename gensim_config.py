"""Campaign settings for gensimWorkflow.py; copy this file for another campaign."""

CONFIG = {
    "cmssw": "CMSSW_16_1_0_pre2",
    "scram_arch": "el9_amd64_gcc13",
    "dataset": "/DoubleElectron_FlatPt-1To100-gun/Phase2Spring24GS-140X_mcRun4_realistic_v4-v1/GEN-SIM",
    "geometry": "ExtendedRun4D110",
    "era": "Phase2C17I13M9",
    "conditions": "auto:phase2_realistic_T35",
    "pileup": "AVE_200_BX_25ns",
    "pileup_input": "dbs:/MinBias_TuneCP5_14TeV-pythia8/Phase2Spring24GS-140X_mcRun4_realistic_v4-v1/GEN-SIM",
    "threads": 1,
    "streams": 1,
    "particle": "ele",
    "digi_step": "DIGI:pdigi_valid,L1TrackTrigger,L1,DIGI2RAW",
    "hlt_step": "L1P2GT,HLT:75e33",
    "digi_customise": [
        "SLHCUpgradeSimulations/Configuration/aging.customise_aging_1000",
        "SimGeneral/MixingModule/customiseStoredTPConfig.higherPtTP",
        "Configuration/DataProcessing/Utils.addMonitoring",
    ],
    "hlt_customise": [
        "SLHCUpgradeSimulations/Configuration/aging.customise_aging_1000",
        "HLTrigger/Configuration/customizeHLTforEGamma.customiseEGammaMenuDev",
        "EgRegresNtuples/EGammaNtuples/customizeHLTForEgammaNtuples.customiseHLTForEGammaNtuples",
    ],
    "hlt_commands": [
        "process.EGammaNtuples.fillLegacyTree = cms.bool(False)",
        "process.EGammaNtuples.ebRecHits = cms.InputTag('hltEcalRecHit','EcalRecHitsEB')",
        "process.EGammaNtuples.eeRecHits = cms.InputTag('hltHGCalRecHit','HGCEERecHits')",
        "process.TFileService = cms.Service('TFileService', fileName=cms.string('output.root'))",
    ],
    "variants": {
        "v4": {"modifiers": [], "superclusters": "hltParticleFlowSuperClusterHGCalFromTICLUnseeded"},
        "v5": {"modifiers": ["ticl_v5"], "superclusters": "hltTiclEGammaSuperClusterProducerUnseeded"},
    },
    "condor": {
        "flavour": "workday", "memory_mb": 8000, "disk_mb": 20000,
        "desired_os": "EL9", "output_endpoint": "root://eosuser.cern.ch/",
    },
}
