function Run=runBOIRecordingWorkflow(Request,ProgressFcn)
%RUNBOIRECORDINGWORKFLOW Shared single-recording GUI/batch orchestration.
% Only a prepared, unchanged request is accepted; use a new output directory.
% Optional ProgressFcn receives each saved RunStatus and its path.
setupOxygenDynamicsPath;
if nargin<2,ProgressFcn=[];end
assert(isempty(ProgressFcn)||isa(ProgressFcn,'function_handle'), ...
    'OxygenDynamics:InvalidRunRequest','ProgressFcn must be a function handle.');
assert(isstruct(Request)&&isscalar(Request)&&all(isfield(Request,{'Schema','Options','Sources','Context','AnalysisParams','InputReview','SettingOrigins'}))&& ...
    strcmp(Request.Schema,'boi-recording-request-1'),'OxygenDynamics:InvalidRunRequest','Prepare the request first.');
% Validate options and effective parameters using the reviewed headers.
% Read the actual headers again only on the verified staged copy.
Current=prepareBOIRecordingRequest(Request.Options,true,Request.InputReview);
if ~isfield(Request,'SourceIdentity')
    % Earlier standalone requests are already bound to true digests, which
    % are checked during the copy. A deferred request always carries stamps.
    assert(all(strlength(string({Request.Sources.SHA256}))==64),'OxygenDynamics:InvalidRunRequest','Source checksums are missing.');
    Request.SourceIdentity=Current.SourceIdentity;
end
assert(isequaln(Current.Options,Request.Options)&&isequaln(Current.Context,Request.Context)&& ...
    isequaln(Current.AnalysisParams,Request.AnalysisParams)&&isequaln(Current.SourceIdentity,Request.SourceIdentity)&& ...
    isequal({Current.Sources.Name},{Request.Sources.Name}),'OxygenDynamics:RunRequestChanged', ...
    'Inputs or settings changed after preflight. Prepare and confirm a new request.');
boiAssertSourceIdentity(Request);
o=Request.Options;out=o.OutputFolder;
[created,message,messageID]=mkdir(out);
assert(created&&isempty(messageID),'OxygenDynamics:RunOutputExists', ...
    'Cannot claim a new run directory (it may already exist): %s. %s',out,message);
started=tic;
Status=struct('Schema','boi-run-status-1','Status','running','Stage','staging', ...
    'StartedUTC',char(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss'Z'")));
software=getOxygenPipelineVersion();
Status.SoftwareVersion=software.Version;Status.SourceCommit=software.SourceCommit;Status.SourceState=software.SourceState;
statusPath=fullfile(out,'RunStatus.json');writeBOIRunJSON(statusPath,Status);reportProgress();
try
    save(fullfile(out,'RunRequest.mat'),'Request');
    writetable(createOxygenRegressionCodeManifest(),fullfile(out,'CodeManifest.csv'));
    rec=fullfile(out,'Recording');mkdir(rec);
    hashes=cell(1,numel(Request.Sources));
    for k=1:numel(Request.Sources)
        name=Request.Sources(k).Name;
        [hashes{k},timeWarning]=oxygenCopyVerified(fullfile(o.RecordingFolder,name),fullfile(rec,name),out,Request.SourceIdentity(k));
        if ~isempty(timeWarning)
            if ~isfield(Status,'Warnings'),Status.Warnings={};end
            Status.Warnings{end+1}=timeWarning;writeBOIRunJSON(statusPath,Status);
        end
    end
    Request=boiBindRecordingRequest(Request,hashes);
    local=validateOxygenRecording(rec,o.SampleHz,o.PixelSizeUm,false,struct());
    files=Request.InputReview.Files;
    assert(local.IsValid && isequaln(local.RawTiffInfo,files.RawTiffInfo) && ...
        isequaln(local.DenoisedTiffInfo,files.DenoisedTiffInfo),'OxygenDynamics:RunSourceChanged', ...
        'Copied movie headers differ from the review.');
    verified=createBOIImportReview(Request.InputReview.Files,o.SampleHz,o.PixelSizeUm,@stagedDigest,rec);
    assert(verified.InputCompatible && isequaln(verified,Request.InputReview), ...
        'OxygenDynamics:RunSourceChanged','Copied declarations or acquisition settings differ from the review.');
    boiAssertSourceIdentity(Request);
    save(fullfile(out,'RunRequest.mat'),'Request');
    Status.Stage='analysis';writeBOIRunJSON(statusPath,Status);reportProgress();
    Master=runOxygenDynamicsMaster(rec,Request.Context);
    assert(isequaln(Master.AnalysisInfo.AnalysisParams,Request.AnalysisParams)&& ...
        strcmp(getBOISupportProfile(Master.AnalysisInfo),o.SupportProfile)&&isequal(boiCameraOffset(Master.AnalysisInfo),boiCameraOffset(o)), ...
        'OxygenDynamics:RunSettingsMismatch','Master effective settings differ from the confirmed request.');
    Status.Stage='statistics';writeBOIRunJSON(statusPath,Status);reportProgress();
    Paths={rec};PostureFile=NaN;PupilFile=NaN;PuffsFile=NaN;WhiskingFile=NaN;
    Mouse={o.Mouse};Genotype={o.Genotype};Condition={o.Condition};DrugID={o.DrugID};Promoter={o.Promoter};
    SampleF=o.SampleHz;Pixelsize=o.PixelSizeUm;Puff_2use=NaN;
    RecordingID=string(Master.AnalysisInfo.RecordingID);
    T=table(Paths,PostureFile,PupilFile,PuffsFile,WhiskingFile,Mouse,Genotype,Condition,DrugID,Promoter,SampleF,Pixelsize,Puff_2use,RecordingID);
    if ~isempty(boiCameraOffset(o)),T.CameraOffsetCounts=boiCameraOffset(o);end
    csv=fullfile(out,'input.csv');writetable(T,csv);
    config=struct('inputCsv',csv,'masterFolder',out,'outputRoot',fullfile(out,'statistics'), ...
        'interactive',false,'imagingMode','BLI','useCuratedSinks',false,'chooseSpecificFolders',false, ...
        'sinkFolderSelection','Recent','surgeFolderSelection','Recent','behaviourFolderSelection','Recent', ...
        'behaviourTimeWindows',{{'3','3','3','3'}},'analysisWindowsCsv','','baselinePairsCsv','','windowPairsCsv','');
    Stats=runOxygenDynamicsStats(config);
    save(fullfile(out,'EngineReturns.mat'),'Master','Stats','config');
    boiAssertSourceIdentity(Request);
    paths={fullfile(out,'RunRequest.mat'),Master.ReviewAuditPath, ...
        fullfile(Master.OutputFolders.OxySinksPath,['OxygenSinks_Urefined' Master.DatafileID '.mat']), ...
        fullfile(Master.OutputFolders.OxySurgesPath,['OxygenSurges' Master.DatafileID '.mat']), ...
        Stats.DataOutputMat,Stats.OutputXlsx,Stats.AnalysisManifest, ...
        fullfile(fileparts(Master.ReviewAuditPath),'AuditCreationReceipt.json'),fullfile(out,'CodeManifest.csv')};
    roles={'Request','EventAudit','SinkMaster','SurgeMaster','DataOutput','Workbook','AnalysisManifest','AuditReceipt','CodeManifest'};
    artifacts=struct('Role',{},'Path',{},'SHA256',{});
    for k=1:numel(paths)
        assert(startsWith(paths{k},[out filesep]),'OxygenDynamics:RunPathMismatch','Output escaped its run directory.');
        artifacts(k)=struct('Role',roles{k},'Path',paths{k}(numel(out)+2:end),'SHA256',oxygenFileSHA256(paths{k}));
    end
    Run=struct('Schema','boi-recording-run-1','Status','complete','SourceSHA256',Request.InputReview.RawSHA256, ...
        'SupportProfile',o.SupportProfile,'Artifacts',artifacts,'ElapsedSeconds',toc(started), ...
        'ScientificStatus','not_established');
    Run.IntensityCalibration=boiIntensityCalibration(Master.AnalysisInfo);
    Run.SoftwareVersion=software.Version;Run.SourceCommit=software.SourceCommit;Run.SourceState=software.SourceState;
    save(fullfile(out,'BOIRun.mat'),'Run');
    Status.Status='complete';Status.Stage='complete';Status.ElapsedSeconds=toc(started);writeBOIRunJSON(statusPath,Status);
    Run=loadBOIRecordingRun(fullfile(out,'BOIRun.mat'));
    reportProgress();
catch err
    Status.Status='failed';Status.ErrorID=err.identifier;Status.ErrorMessage=err.message;
    Status.ElapsedSeconds=toc(started);writeBOIRunJSON(statusPath,Status);reportProgress();rethrow(err);
end
    function digest=stagedDigest(path)
        [~,stem,ext]=fileparts(path);
        digest=hashes{strcmp({Request.Sources.Name},[stem ext])};
    end
    function reportProgress()
        if isempty(ProgressFcn),return;end
        try
            ProgressFcn(Status,statusPath);
        catch progressError
            warning('OxygenDynamics:RunProgressDisplayFailed', ...
                'Run status was saved, but its progress display failed: %s',progressError.message);
        end
    end
end
