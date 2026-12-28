function Config = OxygenDynamics_Config()
%OXYGENDYNAMICS_CONFIG Editable defaults for statistics and verification.

Config = struct();

Config.Stats = struct();
Config.Stats.inputCsv = 'GFAP_GeNL_Ctrl.csv';
Config.Stats.interactive = false;
Config.Stats.useCuratedSinks = false;
Config.Stats.imagingMode = 'BLI'; % 'BLI' or 'iOS'
Config.Stats.chooseSpecificFolders = false;
Config.Stats.sinkFolderSelection = 'Recent'; % 'Recent' or 'Oldest'
Config.Stats.surgeFolderSelection = 'Recent'; % 'Recent' or 'Oldest'
Config.Stats.behaviourFolderSelection = 'Recent'; % 'Recent' or 'Oldest'
Config.Stats.outputRoot = 'Stats_Runs';
Config.Stats.analysisWindowsCsv = '';
Config.Stats.windowPairsCsv = '';
Config.Stats.baselinePairsCsv = ''; % Explicit BaselineRecordingID,ComparisonRecordingID pairs
Config.Stats.behaviourTimeWindows = {'3','3','3','3'}; % manual, movement/whisking, pupil, puff

Config.Verification = struct();
Config.Verification.inputCsv = Config.Stats.inputCsv;
Config.Verification.outputRoot = 'Verification_Reports';
Config.Verification.sinkFolderSelection = Config.Stats.sinkFolderSelection;
Config.Verification.surgeFolderSelection = Config.Stats.surgeFolderSelection;
Config.Verification.behaviourFolderSelection = Config.Stats.behaviourFolderSelection;
Config.Verification.overwriteOutputs = false;
Config.Verification.requireBehaviour = false;
Config.Verification.requireVascularAnnotations = false;

Config.Regression = struct();
Config.Regression.baselinePath = fullfile('Regression_Baselines','OxygenRegressionBaseline.mat');
Config.Regression.throwOnFailure = false;
Config.Regression.createBaselineIfMissing = false;

end
