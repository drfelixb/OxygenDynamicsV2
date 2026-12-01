function tests=testBOIFastBatch
tests=functiontests(localfunctions);
end

function testFullReadsAndLegacyMatching(t)
project=setupOxygenDynamicsPath;
root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));
[raw,denoised]=makeBOIPairDepthMovies(root);
sources=string({raw;denoised});
seconds=["2023-11-14T22:13:20";"2023-11-14T22:13:23"];
for k=1:numel(sources)
    instant=java.time.Instant.parse(java.lang.String(char(seconds(k)+".789Z")));
    java.nio.file.Files.setLastModifiedTime(java.io.File(char(sources(k))).toPath(),java.nio.file.attribute.FileTime.from(instant));
end
folder=fileparts(raw);
rows=table(string(folder),"1","2","whole-image",'VariableNames',{'Paths','SampleF','Pixelsize','BOISupportProfile'});
rows.Mouse="fixture";
b=writeBOIBatchCSV(createBOIBatch(rows),fullfile(root,'working.csv'));

% Interpose only the byte-stream primitive in a private current folder.
% The forwarding copy performs the real I/O and every actual digest.
probe=fullfile(root,'probe');mkdir(probe);
source=fileread(fullfile(project,'helpers','oxygenStreamSHA256.m'));
writeText(fullfile(probe,'measuredStream.m'),strrep(source,'=oxygenStreamSHA256(', '=measuredStream('));
writeText(fullfile(probe,'oxygenStreamSHA256.m'),strjoin([
    "function hash=oxygenStreamSHA256(path,varargin)"
    "if endsWith(path,'.tif') && isempty(varargin)"
    "    id=oxygenFileIdentity(path);f=fopen('movie-verification.log','at');"
    "    fprintf(f,'%s\t%s\n',id.Path,id.Modified);fclose(f);"
    "end"
    "hash=measuredStream(path,varargin{:});"
    "if endsWith(path,'.tif')"
    "    f=fopen('movie-reads.log','at');fprintf(f,'%s\n',path);fclose(f);"
    "end"
    "end"],newline));
previous=pwd;t.addTeardown(@()cd(previous));cd(probe);
log=fullfile(probe,'movie-reads.log');
[b,report]=checkBOIBatch(b);t.assertEqual(report.InputStatus,"Ready");
[plan,b]=prepareBOIBatchQueue(b,root);t.verifyFalse(isfile(log));
[b,outcome]=runBOIBatchQueue(b,plan);t.assertEqual(outcome.Status,'complete',outcome.Message);
clear oxygenChecksumCache
stats=prepareBOIBatchStats(b,root);t.verifyEqual(stats.Counts.Included,1);
run=loadBOIRecordingRun(char(b.Rows.RunFolder));
review=loadBOIEventReview(run.Paths.EventAudit);
t.assertGreaterThan(run.EventCount,0);
readBOIEventReviewFrame(review,1,1);
expected=string({raw;denoised;fullfile(run.Directory,'Recording','preserved.tif');fullfile(run.Directory,'Recording','denoised.tif')});
expected=arrayfun(@(p)string(char(java.io.File(char(p)).getCanonicalPath())),expected);
t.verifyEqual(sort(readlines(log,'EmptyLineRule','skip')),sort(expected));
verified=readlines(fullfile(probe,'movie-verification.log'),'EmptyLineRule','skip');
t.verifyEqual(sort(verified),sort(expected(3:4)+char(9)+seconds+"Z"));
clear oxygenChecksumCache
for k=1:numel(sources)
    staged=oxygenFileIdentity(expected(k+2));
    t.verifyEqual(oxygenChecksumCache(staged,run.Directory),run.Request.Sources(k).SHA256);
end

% A failed attempt can have a fully bound request. If its movie changes,
% checking the row must report the association problem using file metadata.
statusPath=fullfile(run.Directory,'RunStatus.json');
originalStatus=jsondecode(fileread(statusPath));
failed=originalStatus;failed.Status='failed';writeBOIRunJSON(statusPath,failed);
file=java.io.File(raw).toPath();links=javaArray('java.nio.file.LinkOption',0);
originalTime=java.nio.file.Files.getLastModifiedTime(file,links);
java.nio.file.Files.setLastModifiedTime(file,java.nio.file.attribute.FileTime.fromMillis(originalTime.toMillis()+5000));
[~,changed]=checkBOIBatch(b);t.verifyEqual(changed.ResultCheck,"Unavailable");
t.verifyEqual(numel(readlines(log,'EmptyLineRule','skip')),4);
java.nio.file.Files.setLastModifiedTime(file,originalTime);
writeBOIRunJSON(statusPath,originalStatus);

% Convert this disposable fixture to the previous request layout. Keep the
% saved digests and update the index for the changed request bytes.
Request=rmfield(run.Request,'SourceIdentity');
save(run.Paths.Request,'Request');index=load(run.ManifestPath,'Run');Run=index.Run;
k=strcmp({Run.Artifacts.Role},'Request');Run.Artifacts(k).SHA256=oxygenFileSHA256(run.Paths.Request);
save(run.ManifestPath,'Run');
for path=[string(raw),string(denoised)]
    identity=oxygenFileIdentity(path);
    delete(fullfile(run.Directory,'BOIChecksums',[boiPocketDigest(identity.Path) '.json']));
end
b.Rows.AttemptHistory(:)="";clear oxygenChecksumCache
[skip,~]=prepareBOIBatchQueue(b,root);t.verifyEqual(skip.SkippedRowIDs,b.Rows.BatchRowID);
reads=readlines(log,'EmptyLineRule','skip');t.verifyEqual(sort(reads(5:end)),sort(expected(1:2)));
clear oxygenChecksumCache
skip=prepareBOIBatchQueue(b,root);t.verifyEqual(skip.SkippedRowIDs,b.Rows.BatchRowID);
t.verifyEqual(readlines(log,'EmptyLineRule','skip'),reads);
t.verifyFalse(isfolder(fullfile(folder,'BOIChecksums')));
end

function testModificationTimeChangeStopsStart(t)
root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));
source=fullfile(root,'recording');mkdir(source);
path=fullfile(source,'raw.tif');imwrite(uint16(ones(16)),path);
b=createBOIBatch(table(string(source),"1","1",'VariableNames',{'Paths','SampleF','Pixelsize'}));
b=writeBOIBatchCSV(b,fullfile(root,'working.csv'));
[p,b]=prepareBOIBatchQueue(b,root);
file=java.io.File(path);t.assertTrue(file.setLastModified(file.lastModified()+5000));
t.verifyError(@()runBOIBatchQueue(b,p),'OxygenDynamics:BatchQueueChanged');
t.verifyFalse(isfolder(p.QueueFolder));
end

function testUnboundDeclarationStopsBeforeAnalysis(t)
root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));
source=fullfile(root,'recording');mkdir(source);
imwrite(uint16(ones(32)),fullfile(source,'raw.tif'));
declaration=struct('Schema','boi-acquisition-metadata-1','Modality','BOI','RawSHA256',repmat('a',1,64));
writeBOIRunJSON(fullfile(source,'BOIInputMetadata.json'),declaration);
rows=table(string(source),"1","2",'VariableNames',{'Paths','SampleF','Pixelsize'});
b=writeBOIBatchCSV(createBOIBatch(rows),fullfile(root,'working.csv'));
[p,b]=prepareBOIBatchQueue(b,root);t.assertEqual(p.Counts.Run,1);
[~,outcome]=runBOIBatchQueue(b,p);
t.verifyEqual(outcome.ErrorID,'OxygenDynamics:RunSourceChanged');
folder=p.Requests{1}.Options.OutputFolder;status=jsondecode(fileread(fullfile(folder,'RunStatus.json')));
t.verifyEqual(status.Stage,'staging');t.verifyFalse(isfile(fullfile(folder,'EngineReturns.mat')));
end

function testSelectionChanges(t)
[rows,reason]=boiBatchRowSelection([1 2],[2 1 2],3);
t.verifyEqual(sort(rows),[1 2]);t.verifyEmpty(reason);
[rows,reason]=boiBatchRowSelection(rows,2,3);
t.verifyEqual(rows,2);t.verifyEqual(reason,'the selected recordings changed');
end

function writeText(path,body)
f=fopen(path,'wt');closer=onCleanup(@()fclose(f));fprintf(f,'%s\n',char(body));
end
