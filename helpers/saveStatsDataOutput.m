function saveStatsDataOutput(StatsOutputFolderPath,StatsDataOutput,IsBLI,Groups,ByteLimit)
%SAVESTATSDATAOUTPUT Save the main stats DataOutput.mat with legacy fields.

OutputPath = fullfile(StatsOutputFolderPath,'DataOutput.mat');
if nargin<4,Groups={};end
if nargin<5,ByteLimit=[];end
CommonFields = {'Table_OxygenSurges_OutCombo','Table_OxygenSurgeEvents_OutCombo', ...
    'Table_OxygenSinks_OutCombo','Table_OxygenSinkEvents_OutCombo','FiltersOxySinksMetrics', ...
    'FiltersOxySurgesMetrics','Filters_ROIsandEvents','ExportTraces','NumOngoingOxysinks', ...
    'NumOngoingOxysinksPerMm2','SinkCountAreaNormalization','TotalSinkArea_Norm', ...
    'NumOngoingOxysurges','TotalSurgeArea','SinksRaster','SurgesRaster','StatsInfo','HypoxicBurden'};
BLIFields = {'Behaviour_data_combo','Behaviouraldatalogical','ROIs_Traces','ExportTraceCorrs', ...
    'TraceCorrs'};

FieldsToSave = CommonFields;
% Keep the small software identity accessible without loading large stats records.
if isfield(StatsDataOutput,'StatsInfo') && isfield(StatsDataOutput.StatsInfo,'CalculationSoftware')
    StatsDataOutput.CalculationSoftware = StatsDataOutput.StatsInfo.CalculationSoftware;
    FieldsToSave{end+1} = 'CalculationSoftware';
end
if IsBLI
    FieldsToSave = [FieldsToSave,BLIFields];
end
FieldsToSave = FieldsToSave(isfield(StatsDataOutput,FieldsToSave));

% Keep the final name available only for a complete, verified file.
parent=char(StatsOutputFolderPath);
if isempty(parent),parent=pwd;end
temporary=[tempname(parent) '.partial.mat'];
cleanup=onCleanup(@()removeTemporary(temporary));
saveStatsMATFile(temporary,StatsDataOutput,FieldsToSave,Groups,ByteLimit);
options=javaArray('java.nio.file.CopyOption',2);
options(1)=java.nio.file.StandardCopyOption.ATOMIC_MOVE;
options(2)=java.nio.file.StandardCopyOption.REPLACE_EXISTING;
java.nio.file.Files.move(java.io.File(temporary).toPath(),java.io.File(char(OutputPath)).toPath(),options);

end

function removeTemporary(path)
if isfile(path),delete(path);end
end
