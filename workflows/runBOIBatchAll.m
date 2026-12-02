function [batch,result]=runBOIBatchAll(batch,parent,ids,confirm,progress,stop)
% Run the same recording and export services used by the individual steps.
% confirm(plan) is called once, after read-only preflight and before output.
% progress(message,batch) receives durable recording progress.
if nargin<5,progress=[];end
if nargin<6,stop=[];end
assert(~isempty(ids),'OxygenDynamics:BatchSelection','Select at least one recording row.');
assert(isa(confirm,'function_handle'),'OxygenDynamics:BatchConfirmation','Supply one confirmation callback.');
result=struct('Status',"cancelled",'Completed',strings(0,1),'Reused',strings(0,1), ...
    'Failed',strings(0,1),'Held',strings(0,1),'Pending',strings(0,1),'Message',"", ...
    'Parent',"",'Combined',"",'Compact',"",'Traces',"",'TraceDecision',false);
assert(isscalar(string(parent))&&strlength(strtrim(string(parent)))>0, ...
    'OxygenDynamics:BatchQueueStorage','Choose an output folder.');
opened=batch;
parent=java.io.File(char(parent));
if ~parent.isAbsolute(),parent=java.io.File(fullfile(batch.BaseFolder,char(parent.getPath())));end
parent=char(parent.getCanonicalPath());
[batch,selected,listMarker]=boiResumeRunAllList(batch,parent,ids);
ids=batch.Rows.BatchRowID(selected);
[plan,checked]=prepareBOIBatchQueue(batch,parent,ids,false,@checkProgress,true);
boiCheckQueueDestination(plan);
parent=string(plan.OutputParent);
result.Held=plan.ExcludedRowIDs;result.Reused=plan.SkippedRowIDs;
if ~confirm(plan),batch=opened;return;end
if ~isempty(opened.FilePath)&&~strcmp(opened.FilePath,batch.FilePath)
    assert(isfile(opened.FilePath)&&strcmp(opened.FileSHA256,oxygenFileSHA256(opened.FilePath)), ...
        'OxygenDynamics:BatchCSVConflict','The opened list changed. Reopen it before starting.');
end
if ~isempty(batch.FilePath)
    assert(isfile(batch.FilePath)&&strcmp(batch.FileSHA256,oxygenFileSHA256(batch.FilePath)), ...
        'OxygenDynamics:BatchCSVConflict','The opened list changed. Reopen it before starting.');
    assert(~isfolder([batch.FilePath '.boi-execution-lock']),'OxygenDynamics:BatchQueueLocked', ...
        'This working list has an execution lock. Check the saved queue before resuming.');
end
boiCheckQueueDestination(plan);
% Preserve relative history links when rebasing an opened list to its copy.
for row=1:height(checked.Rows)
    paths=boiBatchHistoryPaths(checked.Rows.AttemptHistory(row),checked.BaseFolder);
    checked.Rows.AttemptHistory(row)=string(jsonencode(cellstr(paths)));
end
if isfield(batch,'RunAllWorkingFile')&&strcmp(batch.RunAllWorkingFile,batch.FilePath)&& ...
        strcmp(fileparts(batch.FilePath),parent)
    working=string(batch.FilePath);
else
    working=fullfile(parent,"Working list.csv");sequence=1;
    while isfile(working)||isfolder(working)
        sequence=sequence+1;working=fullfile(parent,compose("Working list %d.csv",sequence));
    end
end
batch=writeBOIBatchCSV(checked,working);
batch.RunAllWorkingFile=batch.FilePath;
if ~isempty(listMarker)&&~isfile(listMarker)
    [~,name,ext]=fileparts(batch.FilePath);
    boiBatchWriteAtomicJSON(listMarker,struct('WorkingList',[name ext]));
end
plan.BatchSnapshot=batch;
plan.PlanSHA256=boiBatchQueueDigest(rmfield(plan,'PlanSHA256'));
result.Parent=parent;
announce("2 of 5 · Analyse");
[batch,outcome]=runBOIBatchQueue(batch,plan,@recordProgress,stop,[],true);
result.Completed=outcome.CompletedRowIDs;result.Failed=outcome.FailedRowIDs;
result.Pending=outcome.PendingRowIDs;
result.Reused=result.Reused(~ismember(result.Reused,result.Failed));
if outcome.Fatal||strcmp(outcome.Status,'stopped')||~isempty(outcome.RecoveryCSV)||~isempty(result.Pending)|| ...
        (strcmp(outcome.Status,'failed')&&isempty(result.Failed))||strcmp(outcome.Status,'writeback-conflict')
    result.Status=string(outcome.Status);result.Message=string(outcome.Message);return
end
if ~isempty(stop)&&stop()
    result.Status="stopped";result.Message="Stopped after the current recording. Run all again to finish.";return
end
ready=plan.SelectedRowIDs(ismember(plan.SelectedRowIDs,[result.Completed;result.Reused]));
result.Status="finished";
if isempty(ready),result.Message="No verified recordings to export.";return;end
step="Combined automatic export";
try
    announce("3 of 5 · "+step);
    [statsPlan,statsBatch]=prepareBOIBatchStats(batch,parent,ready,@exportCheck,true);
    unavailable=setdiff(ready,statsPlan.Included.BatchRowID,'stable');
    if ~isempty(unavailable)
        result.Failed=[result.Failed;unavailable];
        result.Completed=result.Completed(~ismember(result.Completed,unavailable));
        result.Reused=result.Reused(~ismember(result.Reused,unavailable));
        batch=statsBatch;
    end
    meta=boiCompactBatchMetadata(batch.Rows,statsPlan.Included);
    manifests=strings(height(statsPlan.Included),1);
    for k=1:numel(manifests)
        manifests(k)=oxygenFileSHA256(fullfile(statsPlan.Included.RunFolder(k),'BOIRun.mat'));
    end
    key=boiBatchQueueDigest({statsPlan.Included,statsPlan.InputRows,statsPlan.Excluded, ...
        boiBatchEditableInputs(statsPlan.SourceRows),meta,manifests,plan.SelectedRowIDs});
    result.Combined=boiRunAllReceipt('find',parent,'Combined',key);
    if result.Combined==""
        stats=runBOIBatchStats(statsBatch,statsPlan,@statsProgress);
        result.Combined=string(stats.Directory);
        boiRunAllReceipt('save',parent,'Combined',key,result.Combined);
    else
        stats=loadBOIBatchStatsResult(result.Combined);
    end
    step="Compact workbook";announce("4 of 5 · "+step);
    result.Compact=boiRunAllReceipt('find',result.Combined,'Compact',stats.PlanDigest);
    if result.Compact==""
        source=struct('DataOutput',stats.DataOutput,'Workbook',stats.Workbook,'UseWorkbookBurdenTables',true);
        boiExportFailureNotice(result.Combined,step,[]);
        path=boiNextRunAllPath(result.Combined,"Compact workbook",".xlsx");
        compact=exportBOICompactWorkbook(source,{},path,struct('Metadata',meta));
        result.Compact=string(compact.Workbook);
        boiRunAllReceipt('save',result.Combined,'Compact',stats.PlanDigest,result.Compact);
    end
    boiExportFailureNotice(result.Combined,step);
    step="Pocket and nearby-tissue traces";announce("5 of 5 · "+step);
    result.Traces=boiRunAllReceipt('find',result.Combined,'Traces',stats.PlanDigest);
    if result.Traces==""
        traces=preparePocketNearbyTissue(result.Combined,result.Combined,@traceProgress);
        rows=traces.Rows;
        labels=unique(rows(:,{'SourceSHA256','BatchMouse'}));
        conflictingNames=height(labels)>numel(unique(labels.SourceSHA256));
        if conflictingNames||any(rows.Mouse=="" | rows.VerifiedRawFile=="")
            result.TraceDecision=true;
            result.Message="Traces need a decision. Review the mouse names or locate the missing movie.";return
        end
        boiExportFailureNotice(result.Combined,step,[]);
        result.Traces=exportAutomaticPocketTraces(traces,result.Combined,table(),strings(0,1),true,@traceProgress);
        boiRunAllReceipt('save',result.Combined,'Traces',stats.PlanDigest,result.Traces);
    end
    boiExportFailureNotice(result.Combined,step);
catch err
    result.Status="export incomplete";
    result.Message=boiExportFailureNotice(result.Combined,step,err);
end

    function announce(message)
        if ~isempty(progress),progress(char(message),batch);end
    end
    function checkProgress(e)
        announce(sprintf('1 of 5 · Check rows · recording %d of %d · %s',e.CheckIndex,e.CheckCount,e.Label));
    end
    function recordProgress(b,e)
        batch=b;[~,name]=fileparts(plan.ResolvedRows.Paths(plan.ResolvedRows.BatchRowID==e.RowID));
        announce(sprintf('2 of 5 · Analyse · recording %d of %d · %s',e.Index,e.Count,name));
    end
    function exportCheck(e)
        announce(sprintf('3 of 5 · Combined automatic export · recording %d of %d · %s',e.CheckIndex,e.CheckCount,e.Label));
    end
    function statsProgress(e)
        if ~isempty(e.Mouse)
            announce(sprintf('3 of 5 · Combined automatic export · %s · %d of %d',e.Mouse,e.Index,e.Count));
        end
    end
    function traceProgress(message)
        announce("5 of 5 · "+string(message));
    end
end
