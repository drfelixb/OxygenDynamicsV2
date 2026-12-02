function message=boiExportFailureNotice(folder,step,err)
% Mark the affected step in its own result folder. Other verified steps
% and their completion records remain usable when the researcher retries.
marker=fullfile(folder,"INCOMPLETE - "+step+".txt");
if nargin<3
    if isfile(marker),delete(marker);end
    return
end
if isempty(err)
    writelines(step+" is incomplete. Keep the completed recordings and retry the export.",marker);
    return
end
message=step+" failed. "+string(err.message)+newline+newline+ ...
    "Check the reported problem and that the output folder is writable and has space. "+ ...
    "Choose Run all again with the same recordings and output folder to reuse completed work.";
if strlength(folder)>0&&isfolder(folder)
    try
        writelines(message,marker);
    catch markerError
        message=message+newline+"The incomplete notice could not be written. "+string(markerError.message);
    end
end
end
