function saveStatsMATFile(OutputPath,Data,Fields,AppendGroups,ByteLimit)
%SAVESTATSMATFILE Preserve legacy MAT variables, including large batch tables.
if nargin<3,Fields=fieldnames(Data);end
if nargin<4,AppendGroups={};end
if nargin<5,ByteLimit=[];end
% The same groups determine the format, the appended values and the final
% inventory. Ordinary single-write callers supply only their own payload.
allFields=Fields(:);
for k=1:numel(AppendGroups)
    group=AppendGroups{k};
    names=fieldnames(group);
    for j=1:numel(names)
        Data.(names{j})=group.(names{j});
    end
    allFields=[allFields;names]; %#ok<AGROW>
end
assert(numel(unique(allFields))==numel(allFields),'OxygenDynamics:StatsDuplicateVariable', ...
    'A MAT variable was specified in more than one write group.');
format=statsMATSaveFormat(Data,allFields,ByteLimit);
save(OutputPath,'-struct','Data',Fields{:},format);
for k=1:numel(AppendGroups)
    group=AppendGroups{k}; %#ok<NASGU>
    save(OutputPath,'-struct','group','-append');
end
saved=who('-file',OutputPath);
assert(all(ismember(allFields,saved)), ...
    'OxygenDynamics:StatsSaveIncomplete','A required variable was omitted from %s.',OutputPath);
end
