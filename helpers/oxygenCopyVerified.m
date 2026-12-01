function digest=oxygenCopyVerified(source,destination,runFolder,reviewed)
% Measure exactly the bytes written, then independently read the local copy.
identity=oxygenFileIdentity(source);
if nargin>=4
    assert(isequaln(identity,reviewed),'OxygenDynamics:RunSourceChanged','Source changed after review: %s',source);
end
digest=oxygenStreamSHA256(source,destination);
assert(isequaln(identity,oxygenFileIdentity(source)),'OxygenDynamics:RunSourceChanged','Source changed while copying: %s',source);
local=oxygenFileIdentity(destination);
assert(local.Bytes==identity.Bytes && strcmp(oxygenStreamSHA256(destination),digest) && isequaln(local,oxygenFileIdentity(destination)), ...
    'OxygenDynamics:RunSourceChanged','Staged copy could not be verified: %s',destination);
oxygenChecksumCache(identity,runFolder,digest);
oxygenChecksumCache(local,runFolder,digest);
end
