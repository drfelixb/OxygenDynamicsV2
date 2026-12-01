function writePocketTraceWorkbook(folder,conditions,frameCSV,frameCounts)
% Use stable sheet prefixes even for long, repeated or Excel-invalid labels.
file=fullfile(folder,'Pocket_and_nearby_tissue.xlsx');
prefix=compose("C%03d", (1:height(conditions))');
includeFrames=sum(frameCounts)<=1048575; % one header in Excel's 1,048,576 rows
description="Per-frame values are also in the workbook.";
if ~includeFrames
    description="The per-frame table exceeds Excel's row limit. All frames are in Trace_exports/All_pocket_traces.csv.";
end
notes=table(prefix,conditions.Condition,conditions.Folder,frameCounts,repmat(description,height(conditions),1), ...
    'VariableNames',{'SheetPrefix','Condition','CSVFolder','FrameRows','PerFrameTable'});
writetable(notes,file,'Sheet','Notes');
names=["Pocket_index","Windows_by_pocket","Windows_by_mouse","Windows_by_group", ...
    "Aligned_by_mouse","Aligned_by_group","Recording_sources"];
first=2;
for k=1:height(conditions)
    for name=names
        data=readPocketTable(fullfile(folder,conditions.Folder(k),name+".csv"));
        writetable(data,file,'Sheet',prefix(k)+" "+replace(name,"_"," "));
    end
    if includeFrames
        sheet=prefix(k)+" Per frame";
        % Bound memory when the combined CSV is close to the Excel limit.
        last=first+frameCounts(k)-1;
        if frameCounts(k)==0
            data=readPocketTable(frameCSV,[2 2]);
            writetable(data([],:),file,'Sheet',sheet);
        end
        for line=first:25000:last
            data=readPocketTable(frameCSV,[line min(line+24999,last)]);
            writetable(data,file,'Sheet',sheet,'Range',"A"+string(1+line-first+(line>first)), ...
                'WriteVariableNames',line==first);
        end
    end
    first=first+frameCounts(k);
end
end
