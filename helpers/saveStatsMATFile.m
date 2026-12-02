function saveStatsMATFile(OutputPath,Data,Fields)
%SAVESTATSMATFILE Preserve legacy MAT variables, including large batch tables.
if nargin<3,Fields=fieldnames(Data);end
format=statsMATSaveFormat(Data,Fields);
save(OutputPath,'-struct','Data',Fields{:},format);
saved=whos('-file',OutputPath);
assert(all(ismember(Fields,{saved.name})), ...
    'OxygenDynamics:StatsSaveIncomplete','A required variable was omitted from %s.',OutputPath);
end
