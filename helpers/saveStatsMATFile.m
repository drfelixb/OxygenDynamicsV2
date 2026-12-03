function saveStatsMATFile(OutputPath,Data,Fields,Groups,ByteLimit)
%SAVESTATSMATFILE Preserve legacy MAT variables, including large batch tables.
if nargin<3 || isempty(Fields),Fields=fieldnames(Data);end
if nargin<4,Groups={};end
if nargin<5,ByteLimit=[];end
% Save and verify the same complete set of variables used to choose the format.
allFields=Fields(:);
for k=1:numel(Groups)
    group=Groups{k};
    names=fieldnames(group);
    for j=1:numel(names)
        Data.(names{j})=group.(names{j});
    end
    allFields=[allFields;names]; %#ok<AGROW>
end
assert(numel(unique(allFields))==numel(allFields),'OxygenDynamics:StatsDuplicateVariable', ...
    'A MAT variable was specified in more than one write group.');
format=statsMATSaveFormat(Data,allFields,ByteLimit);
save(OutputPath,'-struct','Data',allFields{:},format);
saved=who('-file',OutputPath);
assert(all(ismember(allFields,saved)), ...
    'OxygenDynamics:StatsSaveIncomplete','A required variable was omitted from %s.',OutputPath);
end
