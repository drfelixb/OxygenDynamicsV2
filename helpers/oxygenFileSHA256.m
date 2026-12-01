function hash=oxygenFileSHA256(path,runFolder)
% Reuse checksums for run files and originals associated with a saved run.
identity=oxygenFileIdentity(path);
[folder,~,ext]=fileparts(identity.Path);
if nargin<2
    runFolder='';
    % Most later checks already have an observation in this session.
    hash=oxygenChecksumCache(identity,'');
    if ~isempty(hash),return;end
    if ~strcmpi(ext,'.m')
        while ~isempty(folder)
            if isfile(fullfile(folder,'RunStatus.json')) && isfile(fullfile(folder,'RunRequest.mat'))
                runFolder=folder;break
            end
            parent=fileparts(folder);if strcmp(parent,folder),break;end
            folder=parent;
        end
    end
end
if isempty(runFolder)&&~any(strcmpi(ext,{'.tif','.tiff'}))
    % Keep independent checks on working CSVs, release code and unrelated files.
    hash=oxygenStreamSHA256(identity.Path);return
end
hash=oxygenChecksumCache(identity,runFolder);
if isempty(hash)
    hash=oxygenStreamSHA256(identity.Path);
    assert(isequaln(identity,oxygenFileIdentity(path)),'OxygenDynamics:SourceChanged','File changed while reading: %s',path);
    oxygenChecksumCache(identity,runFolder,hash);
end
end
