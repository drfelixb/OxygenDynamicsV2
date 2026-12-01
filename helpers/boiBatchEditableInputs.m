function inputs=boiBatchEditableInputs(rows)
state={'BatchRowID','InputStatus','AnalysisStatus','ResultCheck','ReviewStatus','RunID','RunFolder', ...
    'StartedUTC','CompletedUTC','SoftwareVersion','BOIBatchSourceCommit','BOIBatchSourceState', ...
    'Stage','ElapsedSeconds','Message','AttemptHistory'};
inputs=removevars(rows,intersect(rows.Properties.VariableNames,state));
inputs=inputs(:,sort(inputs.Properties.VariableNames));
end
