function tests=testBOIBatchAll
tests=functiontests(localfunctions);
end

function testFailureStopResumeAndExports(t)
root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));
[raw,detect]=makeBOIPairDepthMovies(root);good=string(fileparts(raw));
alias=string(fullfile(root,'second'));mkdir(alias);copyfile(raw,alias);copyfile(detect,alias);
lost=string(fullfile(root,'unreadable'));mkdir(lost);copyfile(raw,lost);
out=string(fullfile(root,'results'));mkdir(out);
b=createBOIBatch(table([lost;good;alias;fullfile(root,"missing")],["A";"001";"002";"C"], ...
    repmat("baseline",4,1),repmat("1",4,1),repmat("2",4,1), ...
    'VariableNames',{'Paths','Mouse','Condition','SampleF','Pixelsize'}));
input=fullfile(root,'opened.csv');b=writeBOIBatchCSV(b,input);original=oxygenFileSHA256(input);
% Simulate a destination filesystem rounding the timestamp on first stat.
% Subsequent verification observes the actual on-disk timestamp and bytes.
probe=fullfile(root,'probe');mkdir(probe);originalFolder=pwd;t.addTeardown(@()cd(originalFolder));
impl=fileread(which('oxygenFileIdentity'));
writelines(string(strrep(impl,'=oxygenFileIdentity(','=nativeFileIdentity(')),fullfile(probe,'nativeFileIdentity.m'));
writelines(["function id=oxygenFileIdentity(path)";"persistent seen";"if isempty(seen),seen=strings(0,1);end"; ...
    "p=string(path);";"if contains(p,filesep+""Recording""+filesep)&&endsWith(p,"".tif"")&&~any(p==seen)"; ...
    "    seen(end+1)=p;file=java.io.File(char(p));assert(file.setLastModified(1600000000000));"; ...
    "end";"id=nativeFileIdentity(path);";"end"],fullfile(probe,'oxygenFileIdentity.m'));
cd(probe);
ids=b.Rows.BatchRowID;confirmed=0;stop=false;
[b,first]=runBOIBatchAll(b,out,ids,@confirm,@recording,@stopRequested);
t.assertEqual(first.Status,"stopped",first.Message);
native=loadBOIRecordingRun(b.Rows.RunFolder(2));
status=jsondecode(fileread(fullfile(native.Directory,'RunStatus.json')));
t.verifyNumElements(status.Warnings,2);
for src=native.Request.Sources
    staged=fullfile(native.Directory,'Recording',src.Name);
    t.verifyEqual(oxygenStreamSHA256(staged),src.SHA256);
    t.verifyEqual(oxygenChecksumCache(oxygenFileIdentity(staged),native.Directory),src.SHA256);
end
t.verifyEqual(confirmed,1);t.verifyEqual(first.Failed,ids(1));t.verifyEqual(first.Completed,ids(2));
t.verifyEqual(first.Pending,ids(3));t.verifyEqual(first.Held,ids(4));
t.verifyEqual(oxygenFileSHA256(input),original);
t.assertTrue(isfile(b.FilePath));t.verifyEqual(string(fileparts(b.FilePath)),out);

% The same original CSV and destination also find the saved work after restart.
reopened=readBOIBatchCSV(input);
[~,cancelled]=runBOIBatchAll(reopened,out,ids(2),@reviewResume);
t.verifyEqual(cancelled.Status,"cancelled");t.verifyEqual(oxygenFileSHA256(input),original);
% Reopening the automatically saved working list also preserves its bytes.
savedPath=b.FilePath;before=oxygenFileSHA256(savedPath);b=readBOIBatchCSV(savedPath);
[b,r]=runBOIBatchAll(b,out,ids(2),@(~)true);
t.assertEqual(r.Status,"finished",r.Message);t.assertTrue(isfolder(r.Traces),r.Message);
t.verifyEqual(r.Reused,ids(2));t.verifyEmpty(r.Completed);t.verifyEqual(oxygenFileSHA256(savedPath),before);

% Use the individual combined, compact and trace services on these same
% completed recordings. Their saved stable recording IDs are then identical.
manual=string(fullfile(root,'manual'));mkdir(manual);
[p,checked]=prepareBOIBatchStats(b,manual,ids(2));stats=runBOIBatchStats(checked,p);
source=struct('DataOutput',stats.DataOutput,'Workbook',stats.Workbook,'UseWorkbookBurdenTables',true);
metadata=boiCompactBatchMetadata(b.Rows,stats.Included);
compact=exportBOICompactWorkbook(source,{},fullfile(manual,'manual.xlsx'),struct('Metadata',metadata));
actual=loadBOIBatchStatsResult(r.Combined);
hashes=[string(oxygenFileSHA256(actual.DataOutput)),string(oxygenFileSHA256(stats.DataOutput))];
sa=sheetnames(r.Compact);t.assertEqual(sa,sheetnames(compact.Workbook));
for sheet=sa'
    a=readcell(r.Compact,'Sheet',sheet);d=readcell(compact.Workbook,'Sheet',sheet);
    % Independent exports record their own source MAT digest.
    a(cellfun(@(x)ischar(x)&&strcmp(x,hashes(1)),a))={'verified source'};
    d(cellfun(@(x)ischar(x)&&strcmp(x,hashes(2)),d))={'verified source'};
    t.verifyTrue(isequaln(a,d),"Compact sheet "+sheet);
end
traces=runPocketNearbyTissue(stats.Directory,manual,MakeFigures=false);
csv=dir(fullfile(traces,'**','*.csv'));
for f=csv'
    path=fullfile(f.folder,f.name);other=replace(string(path),traces,r.Traces);
    if strcmp(f.name,'Mouse_identity_map.csv')
        a=readPocketTable(path);d=readPocketTable(other);
        t.verifyEqual(a.SelectionDigest,string(stats.PlanDigest));t.verifyEqual(d.SelectionDigest,string(actual.PlanDigest));
        t.verifyEqual(a(:,1:2),d(:,1:2));
    else
        t.verifyEqual(fileread(path),fileread(other),f.name);
    end
end
[~,again]=runBOIBatchAll(b,out,ids(2),@(~)true);
t.verifyEqual([again.Combined again.Compact again.Traces],[r.Combined r.Compact r.Traces]);
% Lose both verified locations after the compact step. No omission is approved.
delete(fullfile(r.Traces,'Pocket_and_nearby_tissue.xlsx'));
staged=fullfile(native.Directory,'Recording','preserved.tif');offline=false;
[~,missing]=runBOIBatchAll(b,out,ids(2),@(~)true,@disconnect);
t.verifyTrue(missing.TraceDecision,missing.Message);t.verifyEqual(missing.Traces,"");
t.verifyEqual([missing.Combined missing.Compact],[r.Combined r.Compact]);
movefile([raw '.offline'],raw);movefile([staged '.offline'],staged);
[~,conflict]=runBOIBatchAll(b,out,ids(2:3),@(~)true);
t.assertEqual(conflict.Status,"finished",conflict.Message);t.verifyEqual(conflict.Reused,ids(2));
t.verifyEqual(conflict.Completed,ids(3));t.verifyTrue(isfile(conflict.Compact));
t.verifyTrue(conflict.TraceDecision);t.verifyEqual(conflict.Traces,"");
    function yes=confirm(plan)
        confirmed=confirmed+1;t.verifyEqual(plan.Counts.Run,3);t.verifyEqual(plan.Counts.Excluded,1);
        t.verifyEmpty(dir(fullfile(out,'Working list*.csv')));
        movefile(fullfile(lost,'preserved.tif'),fullfile(root,'offline.tif'));yes=true;
    end
    function disconnect(message,~)
        if ~offline&&startsWith(message,'5 of 5')
            movefile(raw,[raw '.offline']);movefile(staged,[staged '.offline']);offline=true;
        end
    end
    function yes=reviewResume(plan)
        t.verifyEqual(plan.SkippedRowIDs,ids(2));t.verifyEqual(plan.Counts.Run,0);yes=false;
    end
    function value=stopRequested()
        value=stop;
    end
    function recording(~,current)
        stop=any(current.Rows.AnalysisStatus=="Complete");
    end
end

function testNumberedEditorAndButton(t)
root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));
[raw,~]=makeBOIPairDepthMovies(root);
b=createBOIBatch(table(string(fileparts(raw)),"001","1","2",'VariableNames',{'Paths','Mouse','SampleF','Pixelsize'}));
out=fullfile(root,'results');mkdir(out);confirmations=0;
[fig,ui]=openBOIBatchEditor(b,@confirm);t.addTeardown(@()delete(fig));
t.verifyEqual(string({ui.Sections.Title}),["1 Recordings","2 Run","3 Results"]);
ui.SelectRows(1);ui.SetOutputParent(out);ui.RunAllButton.ButtonPushedFcn(ui.RunAllButton,[]);
r=ui.State().RunAllResult;t.assertNotEmpty(r,ui.Status.Text);
t.verifyEqual(confirmations,1);t.verifyEqual(r.Status,"finished",r.Message);
t.verifyEqual(r.Completed,b.Rows.BatchRowID);t.verifyTrue(isfile(r.Compact));t.verifyTrue(isfolder(r.Traces));
t.verifyEqual(string(ui.TraceTablesButton.Enable),"on");t.verifyEqual(string(ui.CompactButton.Enable),"on");
    function yes=confirm(plan)
        confirmations=confirmations+1;t.verifyEqual(plan.Counts.Run,1);yes=true;
    end
end

function testCancelAndSharedCameraOffset(t)
root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));movie=fullfile(root,'movie');mkdir(movie);
imwrite(uint16(ones(8)),fullfile(movie,'original.tif'));out=fullfile(root,'results');mkdir(out);
b=createBOIBatch(table(string(movie),"1","2",'VariableNames',{'Paths','SampleF','Pixelsize'}));
b.Shared.CameraOffsetCounts='17';b.SharedConfirmed=true;
[~,r]=runBOIBatchAll(b,out,b.Rows.BatchRowID,@(~)false);
t.verifyEqual(r.Status,"cancelled");t.verifyEqual(numel(dir(out)),2);
path=fullfile(root,'inherited.csv');writeBOIBatchCSV(b,path);loaded=readBOIBatchCSV(path);
t.verifyEqual(loaded.Shared.CameraOffsetCounts,'17');t.verifyEqual(loaded.Rows.CameraOffsetCounts,"");
t.verifyEqual(resolveBOIBatch(loaded).CameraOffsetCounts,"17");
end
