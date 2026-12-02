function format=statsMATSaveFormat(data,fields)
% Tables and strings share object storage in a v7 file. Their combined size
% can exceed the limit even when each named variable fits individually.
format='-v7';
total=0;
for k=1:numel(fields)
    value=data.(fields{k}); %#ok<NASGU>
    info=whos('value');
    total=total+info.bytes;
    if total>=2^31-2^20
        format='-v7.3';
        return
    end
end
end
