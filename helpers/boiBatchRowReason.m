function reason=boiBatchRowReason(message)
% Keep the detailed diagnostic in the recording details and working list.
message=string(message);
if contains(message,'BatchDuplicateSource')
    reason="Same folder in two rows. Remove one row.";
elseif contains(message,'More than one original/raw tif')
    reason="Multiple originals. Choose a single-movie folder.";
elseif contains(message,'No original/raw tif')
    reason="No original movie. Choose its TIFF folder.";
elseif contains(message,'BatchSettingsMissing')
    part=extractBetween(message,"Missing ",". Open CSV");
    reason=strjoin(part,", ")+" missing. Enter it in the row.";
elseif contains(message,'BatchSourceMissing') || contains(message,'BatchForeignPath')
    reason="Folder unavailable. Fix the path or reconnect.";
else
    lines=strip(splitlines(regexprep(message,'[A-Za-z]\w*:[\w:]+:\s*','')));
    lines=lines(strlength(lines)>0 & ~startsWith(lines,["Headers and settings checked","Stimulation metadata"]));
    reason=strjoin(lines," ");
end
end
