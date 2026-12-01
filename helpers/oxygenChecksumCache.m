function hash=oxygenChecksumCache(identity,root,measured)
% Atomic per-path entries keep independent writers from discarding one another's observations.
persistent recent
if isempty(recent),recent=containers.Map('KeyType','char','ValueType','any');end
key=identity.Path;hash='';
if nargin<3 && isKey(recent,key)
    entry=recent(key);
    if isequaln(entry.Identity,identity)
        hash=entry.SHA256;
        if isempty(root)||strcmp(entry.Root,root),return;end
        measured=hash;
    end
end
if ~isempty(root)
    folder=fullfile(root,'BOIChecksums');
    % Some flat legacy fixtures put both run files and originals in one
    % directory. Never create a cache there or follow a redirected cache.
    if java.nio.file.Files.isSymbolicLink(java.io.File(folder).toPath()) || ...
            (~isfolder(folder) && ~isempty(dir(fullfile(root,'*.tif*'))))
        root='';
    end
end
if ~isempty(root)
    file=fullfile(folder,[boiPocketDigest(key) '.json']);
end
if exist('measured','var')
    entry=struct('Identity',identity,'SHA256',measured);
    if ~isempty(root)
        % Read-only historical runs can still be checked in this session.
        [ok,~]=mkdir(folder);
        if ok
            tmp=[tempname(folder) '.json'];
            try
                writeBOIRunJSON(tmp,entry);
                opts=javaArray('java.nio.file.CopyOption',2);
                opts(1)=java.nio.file.StandardCopyOption.ATOMIC_MOVE;
                opts(2)=java.nio.file.StandardCopyOption.REPLACE_EXISTING;
                java.nio.file.Files.move(java.io.File(tmp).toPath(),java.io.File(file).toPath(),opts);
            catch err
                if isfile(tmp),delete(tmp);end
                warning('OxygenDynamics:ChecksumCacheWrite','Using an in-memory checksum for %s. %s',key,err.message);
            end
        end
    end
elseif ~isempty(root)&&isfile(file)
    try
        entry=jsondecode(fileread(file));
        if ~isequaln(entry.Identity,identity)||isempty(regexp(entry.SHA256,'^[a-f0-9]{64}$','once')),return;end
    catch
        return
    end
else
    return
end
entry.Root=root;recent(key)=entry;hash=entry.SHA256;
end
