function metadata=boiCompactBatchMetadata(rows,included)
% Metadata shared by both automatic compact workbook entry points.
[found,ix]=ismember(string(included.BatchRowID),string(rows.BatchRowID));
assert(all(found),'OxygenDynamics:CompactSource','The list lacks an included recording.');
allowed={'Mouse','Experiment','SessionID','Session','Condition','DrugID','Genotype','Promoter','PuffStim','FieldOfViewID','ControlRecordingID', ...
    'RecordingLabel','RecordingDate','Sex','AgeDays','BrainRegion','Project','Operator','Notes','Camera','ExposureTime_ms','Gain','Binning', ...
    'Treatment','Dose','DoseUnit','Route','TreatmentTime','TimeSinceTreatment_min'};
names=intersect(allowed,rows.Properties.VariableNames,'stable');metadata=rows(ix,names);metadata.RecordingID=string(included.RecordingID);
if ismember('Session',metadata.Properties.VariableNames)&&~ismember('SessionID',metadata.Properties.VariableNames)
    metadata.SessionID=metadata.Session;metadata.Session=[];
end
end
