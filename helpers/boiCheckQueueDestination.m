function boiCheckQueueDestination(Plan)
% Protect every prepared folder, linked run and actual TIFF location.
for path=reshape([Plan.ResolvedRows.Paths;Plan.ResolvedRows.RunFolder],1,[])
    if strlength(path)==0,continue;end
    folder=char(java.io.File(char(path)).getCanonicalPath());
    assert(~strcmp(Plan.OutputParent,folder)&&~startsWith(Plan.OutputParent,[folder filesep]), ...
        'OxygenDynamics:BatchQueueOutputInsideSource','Choose an output folder outside all recordings and saved runs.');
end
for i=1:height(Plan.ResolvedRows)
    folder=char(Plan.ResolvedRows.Paths(i));
    if isempty(folder),continue;end
    files=dir(folder);
    for j=1:numel(files)
        [~,~,ext]=fileparts(files(j).name);
        if files(j).isdir || ~any(strcmpi(ext,{'.tif','.tiff'})),continue;end
        source=fileparts(char(java.io.File(fullfile(folder,files(j).name)).getCanonicalPath()));
        assert(~strcmp(Plan.OutputParent,source)&&~startsWith(Plan.OutputParent,[source filesep]), ...
            'OxygenDynamics:BatchQueueOutputInsideSource','Output folder is inside an original recording folder.');
    end
end
end
