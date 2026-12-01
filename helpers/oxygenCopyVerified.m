function [digest,timeWarning]=oxygenCopyVerified(source,destination,runFolder,reviewed)
% Measure exactly the bytes written, then independently read the local copy.
identity=oxygenFileIdentity(source);
if nargin>=4
    assert(isequaln(identity,reviewed),'OxygenDynamics:RunSourceChanged','Source changed after review: %s',source);
end
digest=oxygenStreamSHA256(source,destination);
assert(isequaln(identity,oxygenFileIdentity(source)),'OxygenDynamics:RunSourceChanged','Source changed while copying: %s',source);
% The master saves the staged TIFF's directory date. Match the whole-second
% timestamp of the earlier copy before verifying or caching this file.
instant=java.time.Instant.parse(java.lang.String(identity.Modified));
stamp=java.nio.file.attribute.FileTime.from(instant.truncatedTo(java.time.temporal.ChronoUnit.SECONDS));
timeWarning='';
try
    java.nio.file.Files.setLastModifiedTime(java.io.File(char(destination)).toPath(),stamp);
catch err
    timeWarning=err.message;
end
local=oxygenFileIdentity(destination);
if ~isempty(timeWarning)||~strcmp(local.Modified,char(stamp.toString()))
    timeWarning=sprintf('Copy %s requested timestamp %s, stored %s. %s', ...
        local.Path,char(stamp.toString()),local.Modified,timeWarning);
    warning('OxygenDynamics:CopyTimestamp','%s',timeWarning);
end
assert(local.Bytes==identity.Bytes && strcmp(oxygenStreamSHA256(destination),digest) && isequaln(local,oxygenFileIdentity(destination)), ...
    'OxygenDynamics:RunSourceChanged','Staged copy could not be verified: %s',destination);
oxygenChecksumCache(identity,runFolder,digest);
oxygenChecksumCache(local,runFolder,digest);
end
