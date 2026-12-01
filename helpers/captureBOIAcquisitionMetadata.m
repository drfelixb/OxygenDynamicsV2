function [Snapshot,Resolved,QC] = captureBOIAcquisitionMetadata(RecordingFolder,NFrames,SampleHz,RawSHA256,RequireCompatible,readHash)
%CAPTUREBOIACQUISITIONMETADATA Snapshot optional declarations before detection.
% No live metadata file is retroactively applied to an existing master output.
if nargin<5,RequireCompatible=true;end
file=fullfile(RecordingFolder,'BOIInputMetadata.json');
if nargin<6,readHash=@oxygenFileSHA256;end
Snapshot=struct('State','not_supplied','FileName','BOIInputMetadata.json','RawJSON','','SHA256','');
if isfile(file)
    Snapshot.State='captured';Snapshot.RawJSON=fileread(file);Snapshot.SHA256=readHash(file);
end
% Header review validates the declaration itself. Its binding to the
% measured movie digest is checked after the copy and before analysis.
if nargin==6 && isempty(RawSHA256) && strcmp(Snapshot.State,'captured')
    declaration=jsondecode(Snapshot.RawJSON);
    RawSHA256=declaration.RawSHA256;
    assert(ischar(RawSHA256)&&~isempty(regexp(RawSHA256,'^[a-f0-9]{64}$','once')), ...
        'OxygenDynamics:InvalidInputMetadata','Declaration needs a SHA-256 movie identity.');
end
[Resolved,QC]=resolveBOIAcquisitionMetadata(Snapshot,NFrames,SampleHz,RawSHA256);
if RequireCompatible && ~Resolved.InputCompatible
    holds=QC(QC.Disposition=="hold_recording",:);
    error('OxygenDynamics:UnsupportedBOIInput','BOI input held: %s Action: %s', ...
        strjoin(holds.Message,' '),strjoin(holds.Action,' '));
end
end
