function path=boiNextRunAllPath(parent,name,extension)
% Keep earlier and partially published exports available for inspection.
path=fullfile(string(parent),name+extension);
number=1;
while isfolder(path)||isfile(path)||isfile(path+".receipt.json")
    number=number+1;
    path=fullfile(parent,name+" ("+number+")"+extension);
end
end
