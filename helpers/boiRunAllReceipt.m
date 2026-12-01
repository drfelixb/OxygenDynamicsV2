function location=boiRunAllReceipt(action,parent,step,key,location)
% Store immutable inventories only after an existing writer finishes.
% Check their recorded byte identities before reusing a complete step.
marker="RunAll_"+step+".json"; parent=string(parent);
if strcmp(action,'save')
    location=string(location);
    if isfolder(location)
        files=dir(fullfile(location,'**','*'));files=files(~[files.isdir]);
        paths=fullfile(string({files.folder})',string({files.name})');
    else
        paths=[location;location+".receipt.json"];
    end
    items=struct('Path',{},'SHA256',{});
    for k=1:numel(paths)
        items(k).Path=char(extractAfter(paths(k),strlength(parent)+1));
        items(k).SHA256=oxygenFileSHA256(paths(k));
    end
    record=struct('Key',key,'Location',char(extractAfter(location,strlength(parent)+1)),'Files',items);
    receipt=fullfile(parent,"RunAll_"+string(java.util.UUID.randomUUID())+"_"+marker);
    boiBatchWriteAtomicJSON(char(receipt),record);
    return
end
location="";
matches=dir(fullfile(parent,"RunAll_*_"+marker));
for candidate=reshape(matches,1,[])
    record=jsondecode(fileread(fullfile(candidate.folder,candidate.name)));
    if ~strcmp(record.Key,key),continue;end
    files=record.Files;valid=~isempty(files);
    for k=1:numel(files)
        path=char(java.io.File(char(fullfile(parent,files(k).Path))).getCanonicalPath());
        if ~startsWith(path,char(parent+filesep))||~isfile(path)||~strcmp(oxygenFileSHA256(path),files(k).SHA256)
            valid=false;break
        end
    end
    if valid
        path=string(char(java.io.File(char(fullfile(parent,record.Location))).getCanonicalPath()));
        if startsWith(path,parent+filesep)&&(isfile(path)||isfolder(path)),location=path;return;end
    end
end
end
