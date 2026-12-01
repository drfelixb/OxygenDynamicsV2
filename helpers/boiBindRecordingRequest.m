function request=boiBindRecordingRequest(request,hashes)
% Complete a header review with measured source bytes. Never accept a
% declaration's own claimed movie identity as evidence of its pixel source.
assert(numel(hashes)==numel(request.Sources),'OxygenDynamics:RunSourceChanged','Source inventory changed.');
review=request.InputReview;
for k=1:numel(hashes)
    hash=hashes{k};
    assert(ischar(hash)&&~isempty(regexp(hash,'^[a-f0-9]{64}$','once')), ...
        'OxygenDynamics:RunSourceChanged','A measured source checksum is required.');
    expected=request.Sources(k).SHA256;
    assert(isempty(expected)||strcmp(expected,hash),'OxygenDynamics:RunSourceChanged','Source changed during staging: %s.',request.Sources(k).Name);
    request.Sources(k).SHA256=hash;
end
review.RawSHA256=hashes{1};
for k=1:numel(review.DeclarationFiles)
    name=review.DeclarationFiles(k).Name;
    index=find(strcmp({request.Sources.Name},name));
    review.DeclarationFiles(k).SHA256=hashes{index};
    if strcmp(name,'BOIInputMetadata.json'),field='MetadataSnapshot';else,field='TissueSnapshot';end
    declaration=jsondecode(review.(field).RawJSON);
    assert(strcmp(declaration.RawSHA256,review.RawSHA256),'OxygenDynamics:RunSourceChanged', ...
        '%s belongs to a different original movie. Select the matching declaration.',name);
    review.(field).SHA256=hashes{index};
end
if strcmp(review.MetadataSnapshot.State,'captured')
    review.Acquisition.MetadataSHA256=review.MetadataSnapshot.SHA256;
end
request.InputReview=review;
end
