function [Snapshot,Mask,Declaration] = captureBOITissueSupport(Folder,FrameSize,RawSHA256,readHash)
%CAPTUREBOITISSUESUPPORT Capture an optional decision before the BOI master.
file=fullfile(Folder,'BOITissueSupport.json');
if nargin<4,readHash=@oxygenFileSHA256;end
Snapshot=struct('State','not_supplied','FileName','BOITissueSupport.json','RawJSON','','SHA256','');
if isfile(file)
    Snapshot.State='captured';Snapshot.RawJSON=fileread(file);Snapshot.SHA256=readHash(file);
end
% Header review validates the declaration itself. Its binding to the
% measured movie digest is checked after the copy and before analysis.
if nargin==4 && isempty(RawSHA256) && strcmp(Snapshot.State,'captured')
    declaration=jsondecode(Snapshot.RawJSON);
    RawSHA256=declaration.RawSHA256;
    assert(ischar(RawSHA256)&&~isempty(regexp(RawSHA256,'^[a-f0-9]{64}$','once')), ...
        'OxygenDynamics:InvalidInputMetadata','Declaration needs a SHA-256 movie identity.');
end
[Mask,Declaration]=resolveBOITissueSupport(Snapshot,FrameSize,RawSHA256);
end
