function boiAssertSourceIdentity(request)
% The reviewed inventory includes both movie roles and optional declarations.
folder=request.Options.RecordingFolder;
files=inspectOxygenTiffs(folder);
names=[string({files.RawFiles.name}),string({files.DenoisedFiles.name})];
for name=["BOIInputMetadata.json","BOITissueSupport.json"]
    if isfile(fullfile(folder,name)),names(end+1)=name;end
end
assert(isequal(names(:),string({request.Sources.Name})'),'OxygenDynamics:RunSourceChanged', ...
    'Files were added, removed or renamed in %s. Review the recording again.',folder);
for k=1:numel(request.Sources)
    path=fullfile(folder,request.Sources(k).Name);
    assert(isequaln(oxygenFileIdentity(path),request.SourceIdentity(k)), ...
        'OxygenDynamics:RunSourceChanged','Source path, size or modification time changed: %s',path);
end
end
