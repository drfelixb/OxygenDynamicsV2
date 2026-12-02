function ExportInfo = exportStatsResults(StatsOutputFolderPath,InputCsv,IsBLI,CoreData, ...
    BLIData,BLIWorkbookData,ExportReady,EventSnippetTables,EventSnippetSheetNames)
%EXPORTSTATSRESULTS Save stats MAT outputs and write the stats workbook.

mkdirIfMissing(StatsOutputFolderPath);

if isfield(CoreData,'HypoxicBurden')
    HypoxicBurden = CoreData.HypoxicBurden;
else
    if isfield(CoreData,'HypoxicEventSpecificMetrics')
        HypoxicBurden = createHypoxicBurdenMetrics( ...
            CoreData.TableOxygenSinkEvents,CoreData.HypoxicEventSpecificMetrics,CoreData.TableOxygenSinks);
    else
        HypoxicBurden = createHypoxicBurdenMetrics(CoreData.TableOxygenSinkEvents,table(),CoreData.TableOxygenSinks);
    end
end
CoreData.HypoxicBurden = HypoxicBurden;

% Collect the exact values for every conditional append before choosing the
% format. The same values also feed the workbook and companion files.
groups={};
if isfield(CoreData,'RecordingRegistry')
    RecordingRegistry=CoreData.RecordingRegistry; BaselineContrasts=CoreData.BaselineContrasts;
    if ~ismember('IntensityRatioDefinition',RecordingRegistry.Properties.VariableNames)
        RecordingRegistry=boiIntensityRows(RecordingRegistry,[]);
    end
    RecordingWindowMetrics=CoreData.RecordingWindowMetrics;WindowBaselineContrasts=CoreData.WindowBaselineContrasts;
    [EventMeasurementQC,EventBaselineStatusCounts]=createOxygenMeasurementQC( ...
        RecordingRegistry,CoreData.TableOxygenSinkEvents,CoreData.TableOxygenSurgeEvents);
    registry=struct('RecordingRegistry',RecordingRegistry,'BaselineContrasts',BaselineContrasts, ...
        'RecordingWindowMetrics',RecordingWindowMetrics,'WindowBaselineContrasts',WindowBaselineContrasts, ...
        'EventMeasurementQC',EventMeasurementQC,'EventBaselineStatusCounts',EventBaselineStatusCounts);
    CameraOffsetSummary=boiIntensitySummary(RecordingRegistry);
    groups={registry,struct('CameraOffsetSummary',CameraOffsetSummary)};
end
if IsBLI && isfield(CoreData,'BOIInputContracts')
    BOIInputContracts=CoreData.BOIInputContracts;
    RecordingInputQC=CoreData.RecordingInputQC;
    RecordingFrameExposure=CoreData.RecordingFrameExposure;
    WindowFrameIngredients=CoreData.WindowFrameIngredients;
    audit.BOIInputContracts=BOIInputContracts;
    audit.RecordingInputQC=RecordingInputQC;
    audit.RecordingFrameExposure=RecordingFrameExposure;
    audit.WindowFrameIngredients=WindowFrameIngredients;
    groups{end+1}=audit;
    if isfield(CoreData,'SurgeRecordingWindowMetrics')
        SurgeRecordingWindowMetrics=CoreData.SurgeRecordingWindowMetrics;
        SurgeWindowFrameIngredients=CoreData.SurgeWindowFrameIngredients;
        groups{end+1}=struct('SurgeRecordingWindowMetrics',SurgeRecordingWindowMetrics, ...
            'SurgeWindowFrameIngredients',SurgeWindowFrameIngredients);
    end
end
if IsBLI
    AutomaticAmplitudeExport=createAutomaticAmplitudeExportData(CoreData,HypoxicBurden);
    groups{end+1}=struct('AutomaticAmplitudeExport',AutomaticAmplitudeExport);
end

StatsDataOutput = createStatsDataOutput(CoreData,IsBLI,BLIData);
fprintf('[Stats %s] Saving DataOutput.mat...\n',char(datetime('now','Format','HH:mm:ss')));
saveStatsDataOutput(StatsOutputFolderPath,StatsDataOutput,IsBLI,groups);
fprintf('[Stats %s] Saving core stats MAT tables...\n',char(datetime('now','Format','HH:mm:ss')));
saveStatsCoreTables(StatsOutputFolderPath,CoreData.TableOxygenSinks,CoreData.TableOxygenSinkEvents, ...
    CoreData.TableOxygenSurges,CoreData.TableOxygenSurgeEvents);

OutputXlsx = createStatsExcelOutputPath(StatsOutputFolderPath,InputCsv);
if isfield(CoreData,'RecordingRegistry')
    writetable(EventMeasurementQC,OutputXlsx,'Sheet','EventMeasurementQC');
    writetable(EventBaselineStatusCounts,OutputXlsx,'Sheet','EventBaselineStatusCounts');
    writetable(CameraOffsetSummary,OutputXlsx,'Sheet','CameraOffsetSummary');
    writetable(RecordingRegistry,OutputXlsx,'Sheet','RecordingRegistry');
    writetable(RecordingWindowMetrics,OutputXlsx,'Sheet','RecordingWindowMetrics');
    if ~isempty(WindowBaselineContrasts), writetable(WindowBaselineContrasts,OutputXlsx,'Sheet','WindowBaselineContrasts'); end
    if ~isempty(BaselineContrasts), writetable(BaselineContrasts,OutputXlsx,'Sheet','PairedBaselineContrasts'); end
end
fprintf('[Stats %s] Writing acceptance and run summary sheets...\n',char(datetime('now','Format','HH:mm:ss')));
if IsBLI && isfield(CoreData,'BOIInputContracts')
    writeBOIRecordingInputAudit(StatsOutputFolderPath,OutputXlsx,BOIInputContracts, ...
        RecordingInputQC,RecordingFrameExposure,WindowFrameIngredients);
    if isfield(CoreData,'SurgeRecordingWindowMetrics')
        writetable(SurgeRecordingWindowMetrics,fullfile(StatsOutputFolderPath,'SurgeRecordingWindowMetrics.csv'));
        writetable(SurgeWindowFrameIngredients,fullfile(StatsOutputFolderPath,'SurgeWindowFrameIngredients.csv'));
        writetable(SurgeRecordingWindowMetrics,OutputXlsx,'Sheet','SurgeRecordingWindowMetrics');
        if height(SurgeWindowFrameIngredients)<=1048575
            writetable(SurgeWindowFrameIngredients,OutputXlsx,'Sheet','SurgeWindowFrameIngredients');
        end
        fid=fopen(fullfile(StatsOutputFolderPath,'RecordingInputReview.md'),'a');assert(fid>=0);
        fprintf(fid,'\nSurgeRecordingWindowMetrics and SurgeWindowFrameIngredients add boi-surge-window-exposure-1 evidence. Use the saved surge support for their denominator; the RecordingRegistry area remains the sink area. The two signs are separate and do not cancel. Missing or negative surge amplitudes do not exclude detected events from count, time or coverage. No surge amplitude-area-time composite is defined (NaN). Original sink window tables and contrasts retain their existing semantics.\n');
        fclose(fid);
    end
end
writeStatsAcceptanceSheet(OutputXlsx,struct('StatsInfo',CoreData.StatsInfo, ...
    'DataOutputMat',fullfile(StatsOutputFolderPath,'DataOutput.mat')));
writeStatsRunSummarySheets(OutputXlsx,CoreData.StatsInfo);
writeStatsMetricBasisSheet(OutputXlsx);
writeStatsMetricDefinitionsSheet(OutputXlsx);
if IsBLI
    % Same versioned BOI definitions for GUI and batch; no IOSI scope expansion.
    writeBOIMeasurementDictionary(StatsOutputFolderPath,OutputXlsx);
end
writeStatsNormalizationGuideSheet(OutputXlsx);
fprintf('[Stats %s] Writing event and hypoxic burden sheets...\n',char(datetime('now','Format','HH:mm:ss')));
writeStatsEventTables(OutputXlsx,CoreData.TableOxygenSinkEvents,CoreData.TableOxygenSurgeEvents);
writeHypoxicBurdenWorkbookSheets(OutputXlsx,HypoxicBurden);
fprintf('[Stats %s] Writing grouped metric sheets...\n',char(datetime('now','Format','HH:mm:ss')));
writeStatsMetricWorkbookSheets(OutputXlsx,ExportReady);
if isfield(CoreData,'HypoxicEventSpecificMetrics')
    fprintf('[Stats %s] Exporting event-specific hypoxic metrics...\n',char(datetime('now','Format','HH:mm:ss')));
    EventSpecificExportInfo = exportHypoxicEventSpecificMetrics( ...
        StatsOutputFolderPath,CoreData.HypoxicEventSpecificMetrics,CoreData.StatsInfo);
else
    EventSpecificExportInfo = struct('OutputXlsx','','DataMat','');
end

StatsWorkbookOptions = createStatsWorkbookOptions(IsBLI,BLIWorkbookData);
fprintf('[Stats %s] Writing trace/event-snippet workbook sheets...\n',char(datetime('now','Format','HH:mm:ss')));
writeStatsAnalysisWorkbookOutputs(OutputXlsx,CoreData.ExportTraces,EventSnippetTables, ...
    EventSnippetSheetNames,IsBLI,StatsWorkbookOptions);
fprintf('[Stats %s] Finished workbook export: %s\n',char(datetime('now','Format','HH:mm:ss')),OutputXlsx);

ExportInfo = struct();
ExportInfo.OutputXlsx = OutputXlsx;
ExportInfo.DataOutputMat = fullfile(StatsOutputFolderPath,'DataOutput.mat');
ExportInfo.EventSpecificOutputXlsx = EventSpecificExportInfo.OutputXlsx;
ExportInfo.EventSpecificDataMat = EventSpecificExportInfo.DataMat;
ExportInfo.HypoxicBurden = HypoxicBurden;
if IsBLI
    ExportInfo.AutomaticAmplitude=writeAutomaticAmplitudeExport(StatsOutputFolderPath,OutputXlsx,AutomaticAmplitudeExport);
end
ExportInfo.AnalysisManifest = writeOxygenAnalysisManifest(ExportInfo);

end
