function format=statsMATSaveFormat(data,fields,byteLimit)
% Tables and strings share object storage in a v7 file. Their combined size
% can exceed the limit even when each named variable fits individually.
safeLimit=2^31-2^20;
if nargin<3||isempty(byteLimit)
    byteLimit=safeLimit;
else
    validateattributes(byteLimit,{'numeric'},{'scalar','real','finite','positive','<=',safeLimit});
end
format='-v7';
total=0;
for k=1:numel(fields)
    value=data.(fields{k}); %#ok<NASGU>
    info=whos('value');
    total=total+info.bytes;
    if total>=byteLimit
        format='-v7.3';
        return
    end
end
end
