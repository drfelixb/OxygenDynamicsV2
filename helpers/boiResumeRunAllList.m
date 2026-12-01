function [batch,rows,marker]=boiResumeRunAllList(batch,parent,ids)
% Associate an unchanged opened list with the working copy from Run all.
% New row IDs on a fresh CSV import are matched by the whole ordered input
% table. Completed rows in the recovered copy still undergo native checks.
[found,rows]=ismember(string(ids),batch.Rows.BatchRowID);
assert(all(found)&&numel(unique(rows))==numel(rows),'OxygenDynamics:BatchSelection','Select existing recording rows.');
marker='';
if isempty(batch.FilePath)||isfield(batch,'RunAllWorkingFile')&&strcmp(batch.RunAllWorkingFile,batch.FilePath),return;end
resolved=resolveBOIBatch(batch);
inputs=boiBatchEditableInputs(resolved);
key=boiBatchQueueDigest({batch.FilePath,batch.FileSHA256,inputs,batch.Shared,batch.SharedConfirmed});
marker=fullfile(char(parent),['RunAll_list_' key '.json']);
if ~isfile(marker),return;end
link=jsondecode(fileread(marker));[folder,name,ext]=fileparts(link.WorkingList);
assert(isempty(folder)&&strcmp(ext,'.csv'),'OxygenDynamics:BatchCSVConflict','Invalid saved working-list link.');
path=char(java.io.File(fullfile(parent,[name ext])).getCanonicalPath());
if ~isfile(path)||strcmp(path,batch.FilePath),return;end
assert(strcmp(fileparts(path),char(parent)),'OxygenDynamics:BatchCSVConflict','The working list moved outside the output folder.');
saved=readBOIBatchCSV(path);
assert(saved.WorkingCSV&&isequaln(inputs,boiBatchEditableInputs(resolveBOIBatch(saved))), ...
    'OxygenDynamics:BatchCSVConflict','The saved working list has different inputs. Open it to review the changes.');
batch=saved;batch.RunAllWorkingFile=batch.FilePath;
end
