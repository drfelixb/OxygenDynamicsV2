classdef PocketMarkSession < handle
    % The CSV is the mark list. Its companion binds it to the movie and a saved revision.
    properties (SetAccess=private)
        Marks
        Metadata
    end
    properties (Access=private)
        CSV
        JSON
        Revision = ''
    end
    methods
        function obj=PocketMarkSession(source,marksFile)
            [directory,name,ext]=fileparts(char(marksFile));
            if isempty(directory),directory=pwd;end
            assert(isfolder(directory) && ~isempty(name) && strcmpi(ext,'.csv'), ...
                'MarkPockets:Destination','Choose a CSV in an existing output folder.');
            directory=char(java.io.File(directory).getCanonicalPath());
            checkDestination(directory);
            obj.CSV=fullfile(directory,[name ext]); obj.JSON=fullfile(directory,[name '.json']);
            rejectLinks({obj.CSV,obj.JSON});
            obj.Marks=emptyMarks();
            obj.Metadata=struct('Schema','pockets-by-eye-1','Movie',source,'Software',getOxygenPipelineVersion(), ...
                'FirstChangedUTC','','LastChangedUTC','','NextMarkNumber',1);
            if ~isfile(obj.CSV) && ~isfile(obj.JSON),return;end
            guard=lockFolder(directory); %#ok<NASGU>
            assert(isfile(obj.JSON),'MarkPockets:Incomplete','The companion JSON is missing.');
            m=jsondecode(fileread(obj.JSON));
            assert(isfield(m,'Schema') && strcmp(m.Schema,'pockets-by-eye-1'),'MarkPockets:Format','Unsupported marks file.');
            assert(isequal(m.Movie,source),'MarkPockets:DifferentMovie', ...
                'Movie names, acquisition order, dimensions or SHA-256 digests differ from the saved marks.');
            obj.restoreCSV(m);
            t=readMarks(obj.CSV,obj.Marks);
            assert(numel(unique(t.MarkNumber))==height(t) && all(t.MarkNumber<m.NextMarkNumber), ...
                'MarkPockets:Format','Invalid saved mark numbers.');
            obj.Marks=t; obj.Metadata=m; obj.Revision=oxygenFileSHA256(obj.JSON);
        end
        function id=apply(obj,id,first,last,x,y,display,note)
            src=obj.Metadata.Movie; t=obj.Marks; m=obj.Metadata;
            validateattributes(first,{'numeric'},{'scalar','integer','>=',1,'<=',src.Frames});
            validateattributes(last,{'numeric'},{'scalar','integer','>=',first,'<=',src.Frames});
            validateattributes(x,{'numeric'},{'scalar','integer','>=',1,'<=',src.Width});
            validateattributes(y,{'numeric'},{'scalar','integer','>=',1,'<=',src.Height});
            mode=string(validatestring(display.Mode,{'original','running_mean_ratio'}));
            hz=NaN; window=NaN;
            if mode=="running_mean_ratio"
                window=display.WindowSeconds; hz=display.FramesPerSecond;
                validateattributes(window,{'numeric'},{'scalar','finite','positive'});
                validateattributes(hz,{'numeric'},{'scalar','finite','positive'});
            end
            lim=display.Contrast;
            validateattributes(lim,{'numeric'},{'real','vector','numel',2,'finite','increasing'});
            note=string(note); assert(isscalar(note) && ~ismissing(note),'MarkPockets:Note','Enter one note.');
            nowUTC=timestamp();
            if isempty(id)
                id=m.NextMarkNumber; m.NextMarkNumber=id+1; i=height(t)+1; created=nowUTC;
            else
                i=obj.rowFor(id); created=t.MarkedUTC(i);
            end
            t(i,:)={id,first,last,x,y,mode,window,hz,lim(1),lim(2),note,created};
            obj.save(t,m,nowUTC);
        end
        function remove(obj,id)
            t=obj.Marks; t(obj.rowFor(id),:)=[];
            obj.save(t,obj.Metadata,timestamp());
        end
    end
    methods (Access=private)
        function i=rowFor(obj,id)
            i=find(obj.Marks.MarkNumber==id);
            assert(isscalar(i),'MarkPockets:Selection','Select an existing mark.');
        end
        function save(obj,t,m,nowUTC)
            directory=fileparts(obj.CSV); checkDestination(directory);
            guard=lockFolder(directory); %#ok<NASGU>
            rejectLinks({obj.CSV,obj.JSON});
            if isempty(obj.Revision)
                matches=~isfile(obj.CSV) && ~isfile(obj.JSON);
            else
                matches=isfile(obj.JSON) && strcmp(oxygenFileSHA256(obj.JSON),obj.Revision) && ...
                    isfile(obj.CSV) && strcmp(oxygenFileSHA256(obj.CSV),obj.Metadata.CSVSHA256);
            end
            assert(matches,'MarkPockets:Stale','Marks changed on disk. Reopen the file before editing.');
            token=char(java.util.UUID.randomUUID()); m.StagedCSV=['.pocket-marks-' token '.csv'];
            stage=fullfile(directory,m.StagedCSV); stageJSON=fullfile(directory,['.pocket-marks-' token '.json']);
            cleanupJSON=onCleanup(@()discard(stageJSON));
            if isempty(m.FirstChangedUTC),m.FirstChangedUTC=char(nowUTC);end
            m.LastChangedUTC=char(nowUTC);
            m.Software=getOxygenPipelineVersion();
            try
                % Round-trip floating-point display settings, including fractional frame rates.
                formatted=t;
                for field=["WindowSeconds","FramesPerSecond","ContrastLow","ContrastHigh"]
                    value=t.(field);
                    str=strings(height(t),1);
                    present=isfinite(value);
                    if any(present),str(present)=compose("%.17g",value(present));end
                    formatted.(field)=str;
                end
                writetable(formatted,stage,'Encoding','UTF-8','QuoteStrings','all');
                m.CSVSHA256=oxygenFileSHA256(stage);
                writeBOIRunJSON(stageJSON,m);
                atomicReplace(stageJSON,obj.JSON);
            catch err
                discard(stage);rethrow(err)
            end
            % The published JSON identifies the complete staged CSV if the process stops here.
            atomicReplace(stage,obj.CSV);
            obj.Metadata=m; obj.Marks=t; obj.Revision=oxygenFileSHA256(obj.JSON);
        end
        function restoreCSV(obj,m)
            if isfile(obj.CSV) && strcmp(oxygenFileSHA256(obj.CSV),m.CSVSHA256),return;end
            assert(~isempty(regexp(m.StagedCSV,'^\.pocket-marks-[a-f0-9-]{36}\.csv$','once')), ...
                'MarkPockets:Format','Invalid staged CSV identity.');
            stage=fullfile(fileparts(obj.CSV),m.StagedCSV); rejectLinks({stage});
            assert(isfile(stage) && strcmp(oxygenFileSHA256(stage),m.CSVSHA256), ...
                'MarkPockets:Incomplete','The marks CSV is missing or differs from its saved checksum.');
            atomicReplace(stage,obj.CSV);
        end
    end
end

function t=emptyMarks()
names={'MarkNumber','FirstFrame','LastFrame','X','Y','Display','WindowSeconds','FramesPerSecond', ...
       'ContrastLow','ContrastHigh','Note','MarkedUTC'};
types=repmat({'double'},1,numel(names));types([6 11 12])={'string'};
t=table('Size',[0 numel(names)],'VariableTypes',types,'VariableNames',names);
end

function t=readMarks(path,empty)
opts=detectImportOptions(path,'Delimiter',',','Encoding','UTF-8','VariableNamingRule','preserve');
assert(isequal(opts.VariableNames,empty.Properties.VariableNames),'MarkPockets:Format','Unexpected marks CSV columns.');
words={'Display','Note','MarkedUTC'};
opts.DataLines=[2 Inf];
opts=setvartype(opts,setdiff(opts.VariableNames,words),'double');
opts=setvartype(opts,words,'string');
opts=setvaropts(opts,words,'WhitespaceRule','preserve','TreatAsMissing',{});
t=readtable(path,opts); t.Note(ismissing(t.Note))="";
end

function time=timestamp()
time=string(datetime('now','TimeZone','UTC','Format','yyyy-MM-dd''T''HH:mm:ss.SSS''Z'''));
end

function checkDestination(directory)
root=char(java.io.File(fileparts(fileparts(mfilename('fullpath')))).getCanonicalPath());
p=char(java.io.File(directory).getCanonicalPath());
while true
    assert(~strcmpi(p,root) && ~isfolder(fullfile(p,'.git')) && ~isfile(fullfile(p,'.git')), ...
        'MarkPockets:Repository','Choose a marks file outside the repository.');
    parent=fileparts(p); if strcmp(parent,p),break;end
    p=parent;
end
end

function rejectLinks(paths)
for k=1:numel(paths)
    assert(~java.nio.file.Files.isSymbolicLink(java.io.File(paths{k}).toPath()), ...
        'MarkPockets:Destination','Choose a regular marks file, not a symbolic link.');
end
end

function guard=lockFolder(directory)
% A stable lock inode serializes the two-file commit, including across MATLAB sessions.
path=fullfile(directory,'.pocket-marks.lock');rejectLinks({path});
file=java.io.RandomAccessFile(path,'rw');
try
    lock=file.getChannel().tryLock();
    assert(~isempty(lock),'MarkPockets:Busy','Another marks save is in progress. Try again.');
catch err
    file.close();rethrow(err)
end
guard=onCleanup(@()file.close());
end

function atomicReplace(from,to)
options=javaArray('java.nio.file.CopyOption',2);
options(1)=java.nio.file.StandardCopyOption.ATOMIC_MOVE;
options(2)=java.nio.file.StandardCopyOption.REPLACE_EXISTING;
java.nio.file.Files.move(java.io.File(from).toPath(),java.io.File(to).toPath(),options);
end

function discard(path)
if isfile(path),delete(path);end
end
