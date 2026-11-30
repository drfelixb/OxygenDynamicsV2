classdef PocketMarkMovie < handle
    % TIFF directory information and a sliding per-pixel sum. Pixels are read on demand.
    properties (SetAccess=private)
        Source
    end
    properties (Access=private)
        Paths
        Headers
        LastPages
        Sum
        Count
        Bounds = [1 0]
    end
    methods
        function obj=PocketMarkMovie(movie)
            paths=string(movie);
            if isscalar(paths) && isfolder(paths)
                files=dir(paths);
                names=string({files(~[files.isdir]).name})';
                names=names(endsWith(lower(names),[".tif",".tiff"]));
                paths=fullfile(paths,naturalOrder(names));
            end
            assert(isvector(paths) && ~isempty(paths) && all(isfile(paths)), ...
                'MarkPockets:Movie','Select a TIFF stack or a folder of TIFF parts.');
            obj.Paths=paths(:); n=numel(paths);
            obj.Headers=cell(n,1); pages=zeros(n,1);
            files=repmat(struct('Name','','SHA256','','Frames',0),n,1);
            for k=1:n
                [~,name,ext]=fileparts(paths(k));
                assert(any(strcmpi(ext,{'.tif','.tiff'})),'MarkPockets:Movie','Expected TIFF input.');
                info=imfinfo(paths(k)); obj.Headers{k}=info; pages(k)=numel(info);
                if k==1, width=info(1).Width; height=info(1).Height; end
                assert(all([info.Width]==width & [info.Height]==height) && all(strcmp({info.ColorType},'grayscale')), ...
                    'MarkPockets:Movie','Each TIFF page must be a grayscale image of the same size.');
                files(k)=struct('Name',char(name+ext),'SHA256',oxygenFileSHA256(paths(k)),'Frames',pages(k));
            end
            assert(numel(unique(string({files.Name})))==n,'MarkPockets:Movie','Each part must have a distinct file name.');
            obj.LastPages=cumsum(pages);
            obj.Source=struct('Files',files,'Width',width,'Height',height,'Frames',sum(pages));
        end
        function [pixels,part]=frame(obj,index)
            validateattributes(index,{'numeric'},{'scalar','integer','>=',1,'<=',obj.Source.Frames});
            part=find(obj.LastPages>=index,1);
            page=index-obj.LastPages(part)+obj.Source.Files(part).Frames;
            pixels=imread(obj.Paths(part),'Index',page,'Info',obj.Headers{part});
        end
        function pixels=relativeFrame(obj,index,seconds,hz)
            validateattributes(seconds,{'numeric'},{'scalar','positive','finite'});
            validateattributes(hz,{'numeric'},{'scalar','positive','finite'});
            pixels=double(obj.frame(index));
            n=max(1,round(seconds*hz));
            first=max(1,index-floor((n-1)/2)); last=min(obj.Source.Frames,index+floor(n/2));
            old=obj.Bounds;
            % Rebuild on a distant seek. For playback, only the two window edges move.
            if isempty(obj.Sum) || old(2)<first || old(1)>last
                obj.Sum=zeros(size(pixels)); obj.Count=zeros(size(pixels)); obj.Bounds=[1 0];
                obj.accumulate(first:last,1);
            else
                obj.accumulate(old(1):first-1,-1); obj.accumulate(last+1:old(2),-1);
                obj.accumulate(first:old(1)-1,1); obj.accumulate(old(2)+1:last,1);
            end
            obj.Bounds=[first last];
            background=obj.Sum./obj.Count;
            pixels=pixels./background;
            pixels(~isfinite(pixels) | background==0)=NaN;
        end
    end
    methods (Access=private)
        function accumulate(obj,indices,sign)
            try
                for i=indices
                    x=double(obj.frame(i)); finite=isfinite(x); x(~finite)=0;
                    obj.Sum=obj.Sum+sign*x; obj.Count=obj.Count+sign*finite;
                end
            catch err
                obj.Sum=[]; obj.Count=[]; obj.Bounds=[1 0]; rethrow(err);
            end
        end
    end
end

function ordered=naturalOrder(names)
% Zero-pad numeric runs so that part2 precedes part10, including multi-number names.
keys=lower(names);
for i=1:numel(names)
    parts=regexp(char(keys(i)),'\d+|\D+','match');
    for j=1:numel(parts)
        if isstrprop(parts{j}(1),'digit')
            parts{j}=char(pad(string(parts{j}),max(strlength(names)),'left','0'));
        end
    end
    keys(i)=string([parts{:}]);
end
[~,order]=sortrows([keys names]); ordered=names(order);
end
