function Request=prepareBOIRecordingRequest(Options,headersOnly,Review)
%PREPAREBOIRECORDINGREQUEST Read-only, shared GUI/batch settings boundary.
% Required: RecordingFolder, OutputFolder (new), SampleHz, PixelSizeUm,
% SupportProfile. Labels are optional and default explicitly to unspecified.
setupOxygenDynamicsPath;
if nargin<2,headersOnly=false;end
required={'RecordingFolder','OutputFolder','SampleHz','PixelSizeUm','SupportProfile'};
labels={'Mouse','Condition','DrugID','Genotype','Promoter'};
assert(isstruct(Options)&&isscalar(Options)&&all(isfield(Options,required)), ...
    'OxygenDynamics:InvalidRunRequest','Supply one options struct with recording/output folders, sample rate, pixel size and support profile.');
unknown=setdiff(fieldnames(Options),[required labels {'CameraOffsetCounts'}]);
assert(isempty(unknown),'OxygenDynamics:InvalidRunRequest','Unsupported request fields: %s.',strjoin(unknown,', '));
offset=boiCameraOffset(Options);
if ~isempty(offset)
    Options.CameraOffsetCounts=offset;
elseif isfield(Options,'CameraOffsetCounts')
    Options=rmfield(Options,'CameraOffsetCounts');
end
supplied=fieldnames(Options);
for k=1:numel(labels)
    if ~isfield(Options,labels{k}),Options.(labels{k})='unspecified';end
end
for field=[{'RecordingFolder','OutputFolder','SupportProfile'} labels]
    v=Options.(field{1});
    if strcmp(field{1},'SupportProfile')&& ...
            ((ischar(v)&&isempty(strtrim(v)))||(isstring(v)&&isscalar(v)&&strlength(strtrim(v))==0))
        error('OxygenDynamics:InvalidRunRequest', ...
            ['Choose a Detection support option, then click Review settings again. ' ...
            'Use Reviewed craniotomy ROI when you have a matching saved tissue boundary, ' ...
            'or Automatic tissue estimate (legacy) to estimate tissue from image intensity without a preset ROI.']);
    end
    assert((ischar(v)&&isrow(v)||isstring(v)&&isscalar(v))&&strlength(strtrim(string(v)))>0, ...
        'OxygenDynamics:InvalidRunRequest','%s must contain explicit text.',field{1});
    Options.(field{1})=char(v);
end
for field={'SampleHz','PixelSizeUm'}
    v=Options.(field{1});
    assert(isnumeric(v)&&isscalar(v)&&isreal(v)&&isfinite(v)&&v>0, ...
        'OxygenDynamics:InvalidRunRequest','%s must be a positive finite number.',field{1});
    Options.(field{1})=double(v);
end
Options.RecordingFolder=char(java.io.File(Options.RecordingFolder).getCanonicalPath());
Options.OutputFolder=char(java.io.File(Options.OutputFolder).getCanonicalPath());
assert(~isfolder(Options.OutputFolder)&&~isfile(Options.OutputFolder), ...
    'OxygenDynamics:RunOutputExists','Choose a new run directory; previous results are never overwritten.');
assert(~strcmp(Options.OutputFolder,Options.RecordingFolder)&& ...
    ~startsWith(Options.OutputFolder,[Options.RecordingFolder filesep]), ...
    'OxygenDynamics:InvalidRunRequest','Keep the new run outside the source recording folder.');
profile=getBOISupportProfile(struct('BOISupportProfile',Options.SupportProfile));
if nargin<3 && headersOnly
    files=validateOxygenRecording(Options.RecordingFolder,Options.SampleHz,Options.PixelSizeUm,false,struct());
    Review=createBOIImportReview(files,Options.SampleHz,Options.PixelSizeUm,@(~)'');
elseif nargin<3
    Review=reviewBOIRecordingInput(Options.RecordingFolder,Options.SampleHz,Options.PixelSizeUm);
end
assert(Review.Files.IsValid&&Review.InputCompatible&&~startsWith(Review.Status,'held_'), ...
    'OxygenDynamics:RunInputHeld','Input preflight did not pass. %s',strjoin(Review.QC.Message,' '));
params=createOxygenMasterParams(Options.PixelSizeUm,Options.SampleHz);
if strcmp(profile,'craniotomy-roi-1')
    sz=[Review.Files.RawTiffInfo.Height Review.Files.RawTiffInfo.Width];
    rawHash=Review.RawSHA256;
    if headersOnly && strcmp(Review.TissueSnapshot.State,'captured')
        rawHash=Review.TissueDeclaration.RawSHA256;
    end
    mask=resolveBOITissueSupport(Review.TissueSnapshot,sz,rawHash);
    validateBOIDetectionMask(mask,sz);
    b=params.Pixel_frame;
    assert(all(sz>2*b),'OxygenDynamics:InvalidDetectionSupport','Recording is smaller than the existing sink border exclusion.');
    validateBOIDetectionMask(mask(b+1:end-b,b+1:end-b),sz-2*b);
end
paths={Review.Files.RawFile};
if ~isempty(Review.Files.DenoisedFile),paths{end+1}=Review.Files.DenoisedFile;end
for k=1:numel(Review.DeclarationFiles)
    paths{end+1}=fullfile(Options.RecordingFolder,Review.DeclarationFiles(k).Name); %#ok<AGROW>
end
sources=struct('Name',{},'SHA256',{});
for k=1:numel(paths)
    [~,name,ext]=fileparts(paths{k});
    hash='';
    if ~headersOnly,hash=oxygenFileSHA256(paths{k});end
    sources(k)=struct('Name',[name ext],'SHA256',hash);
end
context=createLegacyRecordingContext(Options.SampleHz,Options.Mouse,Options.Condition, ...
    Options.PixelSizeUm,Options.Genotype,Options.Promoter,Options.DrugID,NaN,NaN,NaN,'N',profile);
context.SaveBOIReviewEvidence=true;
if ~isempty(offset),context.CameraOffsetCounts=offset;end
provenance=struct();
for f=fieldnames(Options)'
    provenance.(f{1})='explicit';
    if ~ismember(f{1},supplied),provenance.(f{1})='default: unspecified';end
end
Request=struct('Schema','boi-recording-request-1','Options',Options,'Sources',sources, ...
    'Context',context,'AnalysisParams',params,'SettingOrigins',provenance,'InputReview',Review);
Request.SourceIdentity=cellfun(@oxygenFileIdentity,paths);
if headersOnly
    % Use any previously measured digest to reject an already-known mismatch.
    known=oxygenChecksumCache(Request.SourceIdentity(1),'');
    for field={'MetadataSnapshot','TissueSnapshot'}
        snapshot=Review.(field{1});
        if ~isempty(known)&&strcmp(snapshot.State,'captured')
            declaration=jsondecode(snapshot.RawJSON);
            assert(strcmp(declaration.RawSHA256,known),'OxygenDynamics:RunInputHeld','Declaration belongs to another movie.');
        end
    end
end
end
