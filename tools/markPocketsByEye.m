function fig=markPocketsByEye(movie,marksFile)
%MARKPOCKETSBYEYE Mark visible pockets directly on original grayscale TIFF frames.
% markPocketsByEye(movie,marksFile) opens a TIFF or a folder of TIFF parts.
% Folder parts use natural filename order (part2 before part10). For another
% acquisition order pass a string vector of filenames in the desired order.
% The optional running mean needs the acquisition rate in frames per second.
% Saving a mark writes the CSV and a same-stem JSON outside the repository.
stack=PocketMarkMovie(movie); source=stack.Source;
session=PocketMarkSession(source,marksFile);
frame=1; selected=[]; centre=[]; picked=[]; overlay=gobjects(0);
fig=uifigure('Name','Mark pockets by eye','Position',[100 100 1080 720],'Visible','off');
clock=[];
try
    layout=uigridlayout(fig,[3 2]);layout.ColumnWidth={'1x',320};layout.RowHeight={'1x',34,30};
    ax=uiaxes(layout);ax.Layout.Row=1;ax.Layout.Column=1;
    firstImage=stack.frame(1);
    pic=image(ax,'CData',firstImage,'CDataMapping','scaled','ButtonDownFcn',@pickCentre,'Tag','MovieImage');
    ax.YDir='reverse';ax.DataAspectRatio=[1 1 1];colormap(ax,gray(256));hold(ax,'on');fitView();
    xlabel(ax,'x (column)');ylabel(ax,'y (row)');

    side=uigridlayout(layout,[16 2]);side.Layout.Row=1;side.Layout.Column=2;
    side.RowHeight={26,26,26,26,26,26,28,'1x',28,26,26,26,26,26,30,30};
    side.ColumnWidth={'1x','1x'};side.RowSpacing=4;
    label(1,'Display'); mode=uidropdown(side,'Items',{'Original','Running-mean ratio'}, ...
        'Tag','Display','ValueChangedFcn',@changeDisplay);place(mode,1,2);
    label(2,'Window (seconds)');window=number(2,2,60,'WindowSeconds',@changeDisplay);
    label(3,'Acquisition frames/s'); rate=uieditfield(side,'text','Placeholder','Enter for ratio display', ...
        'Tag','FramesPerSecond','ValueChangedFcn',@changeDisplay);place(rate,3,2);
    label(4,'Contrast low');low=number(4,2,0,'ContrastLow',@contrastChanged);
    label(5,'Contrast high');high=number(5,2,1,'ContrastHigh',@contrastChanged);
    button(side,6,1,'Auto contrast',@(~,~)render(true),'AutoContrast');
    button(side,6,2,'Movie parts',@showParts,'MovieParts');
    h=uilabel(side,'Text','Saved marks');place(h,7,[1 2]);
    list=uilistbox(side,'Items',{},'Tag','MarkList','ValueChangedFcn',@selectMark);place(list,8,[1 2]);
    button(side,9,1,'New mark',@newMark,'NewMark');button(side,9,2,'Delete selected',@deleteMark,'DeleteMark');
    centreText=uilabel(side,'Text','Click the pocket centre.');place(centreText,10,[1 2]);
    button(side,11,1,'Set first to current',@(~,~)setBound(true),'SetFirst');
    first=number(11,2,1,'FirstFrame',[]);
    button(side,12,1,'Set last to current',@(~,~)setBound(false),'SetLast');
    last=number(12,2,1,'LastFrame',[]);
    label(13,'Note');note=uieditfield(side,'text','Tag','MarkNote');place(note,13,2);
    saveButton=button(side,14,[1 2],'Save new mark',@saveMark,'SaveMark');
    h=uilabel(side,'Text','The centre click records the display settings.');place(h,15,[1 2]);

    nav=uigridlayout(layout,[1 11]);nav.Layout.Row=2;nav.Layout.Column=[1 2];
    nav.ColumnWidth={96,60,55,55,55,55,60,'1x',60,60,45};nav.Padding=[0 0 0 0];
    play=button(nav,1,1,'Play (10 fps)',@togglePlay,'PlayPause');
    jumps=[-100 -10 -1 1 10 100];
    for j=1:numel(jumps)
        step=jumps(j);button(nav,1,j+1,sprintf('%+d',step),@(~,~)stepBy(step),sprintf('Step%d',step));
    end
    slider=uislider(nav,'Limits',[1 max(2,source.Frames)],'Value',1,'MajorTicks',[],'MinorTicks',[], ...
        'Tag','FrameSlider','ValueChangedFcn',@(src,~)seek(round(src.Value)));place(slider,1,8);
    if source.Frames==1,slider.Enable='off';end
    button(nav,1,9,'Zoom +',@(~,~)zoomView(.5),'ZoomIn');
    button(nav,1,10,'Zoom −',@(~,~)zoomView(2),'ZoomOut');
    button(nav,1,11,'Fit',@(~,~)fitView(),'Fit');
    status=uilabel(layout,'Text','');place(status,3,[1 2]);
    clock=timer('ExecutionMode','fixedSpacing','Period',.1,'TimerFcn',@advance,'BusyMode','drop');
    fig.DeleteFcn=@dispose;
    refreshList();render(true);fig.Visible='on';
catch err
    if ~isempty(clock) && isvalid(clock),delete(clock);end
    delete(fig);rethrow(err)
end

    function label(r,txt)
        place(uilabel(side,'Text',txt),r,1);
    end
    function field=number(r,c,v,tag,cb)
        field=uieditfield(side,'numeric','Value',v,'Tag',tag);
        if ~isempty(cb),field.ValueChangedFcn=cb;end
        place(field,r,c);
    end
    function pauseMovie()
        if ~isempty(clock) && isvalid(clock) && strcmp(clock.Running,'on'),stop(clock);end
        play.Text='Play (10 fps)';
    end
    function togglePlay(~,~)
        if strcmp(clock.Running,'on'),pauseMovie();return;end
        if frame==source.Frames,frame=1;render(false);end
        play.Text='Pause';start(clock);
    end
    function advance(~,~)
        if frame>=source.Frames,pauseMovie();return;end
        frame=frame+1;
        try
            render(false);
        catch err
            pauseMovie();status.Text=err.message;
        end
    end
    function stepBy(delta)
        seek(frame+delta);
    end
    function seek(value)
        pauseMovie();frame=min(source.Frames,max(1,value));render(false);
    end
    function changeDisplay(~,~)
        pauseMovie();hz=str2double(rate.Value);
        if strcmp(mode.Value,'Running-mean ratio') && ...
                ~(isfinite(hz) && hz>0 && isfinite(window.Value) && window.Value>0)
            mode.Value='Original';
            status.Text='Enter a positive acquisition rate and window before choosing the ratio display.';
        end
        render(true);
    end
    function contrastChanged(~,~)
        limits=[low.Value high.Value];
        if all(isfinite(limits)) && limits(1)<limits(2)
            ax.CLim=limits;
        else
            low.Value=ax.CLim(1);high.Value=ax.CLim(2);status.Text='Contrast high must exceed contrast low.';
        end
    end
    function render(auto)
        if strcmp(mode.Value,'Original')
            [im,part]=stack.frame(frame);description='Original counts';
        else
            hz=str2double(rate.Value);im=stack.relativeFrame(frame,window.Value,hz);
            part=find(cumsum([source.Files.Frames])>=frame,1);
            description=sprintf('Frame / running mean (%g s at %g frames/s)',window.Value,hz);
        end
        finite=isfinite(im);pic.CData=im;pic.AlphaData=finite;
        if auto
            values=double(im(finite));
            if isempty(values),lim=[0 1];else,lim=[min(values) max(values)];end
            if lim(1)==lim(2),lim=lim+[-1 1]*max(1,eps(lim(1)));end
            ax.CLim=lim;low.Value=lim(1);high.Value=lim(2);
        end
        title(ax,sprintf('Frame %d / %d   |   %s   |   %s',frame,source.Frames,description,source.Files(part).Name), ...
            'Interpreter','none');slider.Value=frame;drawMarks();
    end
    function drawMarks()
        delete(overlay);overlay=gobjects(0);t=session.Marks;
        for i=find(t.FirstFrame<=frame & t.LastFrame>=frame)'
            overlay(end+1)=plot(ax,t.X(i),t.Y(i),'yo','MarkerSize',12,'HitTest','off','PickableParts','none'); %#ok<AGROW>
            overlay(end+1)=text(ax,t.X(i),t.Y(i),"  "+t.MarkNumber(i),'Color','y','VerticalAlignment','bottom', ...
                'HitTest','off','PickableParts','none'); %#ok<AGROW>
        end
        if ~isempty(centre) && first.Value<=frame && last.Value>=frame
            overlay(end+1)=plot(ax,centre(1),centre(2),'c+','MarkerSize',12,'HitTest','off','PickableParts','none');
        end
    end
    function pickCentre(~,event)
        pauseMovie();xy=round(event.IntersectionPoint(1:2));
        if any(xy<1) || xy(1)>source.Width || xy(2)>source.Height,return;end
        if isempty(centre),first.Value=frame;last.Value=frame;end
        centre=xy;picked=struct('Mode',"original",'FramesPerSecond',NaN, ...
            'WindowSeconds',NaN,'Contrast',ax.CLim);
        if strcmp(mode.Value,'Running-mean ratio')
            picked.Mode="running_mean_ratio";picked.FramesPerSecond=str2double(rate.Value);picked.WindowSeconds=window.Value;
        end
        showCentre();drawMarks();
    end
    function showCentre()
        centreText.Text=sprintf('Centre (x, y) = (%d, %d)',centre);
    end
    function setBound(isFirst)
        pauseMovie();
        if isFirst,first.Value=frame;else,last.Value=frame;end
        drawMarks();
    end
    function newMark(~,~)
        pauseMovie();selected=[];centre=[];picked=[];first.Value=frame;last.Value=frame;note.Value='';
        list.Value={};centreText.Text='Click the pocket centre.';saveButton.Text='Save new mark';drawMarks();
    end
    function refreshList()
        t=session.Marks;list.Items=cellstr(compose('#%d   frames %d–%d   (%d, %d)', ...
            t.MarkNumber,t.FirstFrame,t.LastFrame,t.X,t.Y));list.ItemsData=t.MarkNumber';
        if isempty(selected),list.Value={};else,list.Value=selected;end
    end
    function selectMark(~,~)
        if isempty(list.Value),return;end
        pauseMovie();selected=list.Value;
        r=session.Marks(session.Marks.MarkNumber==selected,:);centre=[r.X r.Y];showCentre();
        first.Value=r.FirstFrame;last.Value=r.LastFrame;note.Value=char(r.Note);
        picked=struct('Mode',r.Display,'WindowSeconds',r.WindowSeconds,'FramesPerSecond',r.FramesPerSecond, ...
            'Contrast',[r.ContrastLow r.ContrastHigh]);
        saveButton.Text='Save changes';seek(r.FirstFrame);
    end
    function saveMark(~,~)
        pauseMovie();
        if isempty(centre),status.Text='Click the pocket centre before saving.';return;end
        try
            selected=session.apply(selected,first.Value,last.Value,centre(1),centre(2),picked,note.Value);
            refreshList();saveButton.Text='Save changes';drawMarks();status.Text=sprintf('Saved mark #%d.',selected);
        catch err
            status.Text=err.message;
        end
    end
    function deleteMark(~,~)
        if isempty(selected),return;end
        pauseMovie();answer=uiconfirm(fig,sprintf('Delete mark #%d?',selected),'Delete mark', ...
            'Options',{'Delete','Cancel'},'DefaultOption',2,'CancelOption',2);
        if strcmp(answer,'Delete')
            try
                session.remove(selected);selected=[];refreshList();newMark([],[]);status.Text='Mark deleted.';
            catch err
                status.Text=err.message;
            end
        end
    end
    function fitView()
        ax.XLim=[.5 source.Width+.5];ax.YLim=[.5 source.Height+.5];
    end
    function zoomView(factor)
        middle=[mean(ax.XLim) mean(ax.YLim)];
        if ~isempty(centre),middle=centre;end
        span=min([source.Width source.Height],max(1,[diff(ax.XLim) diff(ax.YLim)]*factor));
        lo=max(.5,min([source.Width source.Height]+.5-span,middle-span/2));
        ax.XLim=[lo(1) lo(1)+span(1)];ax.YLim=[lo(2) lo(2)+span(2)];
    end
    function showParts(~,~)
        uialert(fig,strjoin(string({source.Files.Name}),newline),'TIFF parts in frame order','Icon','info');
    end
    function dispose(~,~)
        if isvalid(clock),stop(clock);delete(clock);end
    end
end

function b=button(parent,r,c,txt,cb,tag)
b=uibutton(parent,'Text',txt,'ButtonPushedFcn',cb,'Tag',tag);place(b,r,c);
end

function place(item,row,column)
item.Layout.Row=row;item.Layout.Column=column;
end
