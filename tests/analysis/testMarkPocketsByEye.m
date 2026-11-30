function tests=testMarkPocketsByEye
tests=functiontests(localfunctions);
end
function setupOnce(~),setupOxygenDynamicsPath;end

function [folder,file,pages]=fixture(t)
root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));
folder=fullfile(root,'movie');mkdir(folder);file=fullfile(root,'marks.csv');
pages=repmat(uint16(100),7,12,6);
pages(3,9,3:5)=40;
for k=1:6
    part='part2.tif';if k>3,part='part10.tif';end
    imwrite(pages(:,:,k),fullfile(folder,part),'WriteMode','append','Compression','none');
end
end
function d=displaySettings()
d=struct('Mode',"running_mean_ratio",'WindowSeconds',60,'FramesPerSecond',7/3,'Contrast',[.1 1+eps]);
end

function testRawCoordinatesAndRunningMean(t)
[folder,~,pages]=fixture(t);m=PocketMarkMovie(folder);
t.verifyEqual(string({m.Source.Files.Name}),["part2.tif","part10.tif"]);
t.verifyEqual([m.Source.Width,m.Source.Height,m.Source.Frames],[12 7 6]);
for k=[1 2 3 4 5 6 2]
    orig=m.frame(k);t.verifyEqual(orig,pages(:,:,k));
    [y,x]=find(orig==40);
    if k>=3 && k<=5,t.verifyEqual([x y],[9 3]);else,t.verifyEmpty(x);end
    frames=max(1,k-1):min(6,k+1);
    t.verifyEqual(m.relativeFrame(k,1.5,2),double(orig)./mean(double(pages(:,:,frames)),3),'AbsTol',1e-14);
end
% Changing the window at the same frame also updates the cached mean.
t.verifyEqual(m.relativeFrame(2,60,1),double(pages(:,:,2))./mean(double(pages),3),'AbsTol',1e-14);
end

function testCSVAndJSONRoundTrip(t)
[folder,file]=fixture(t);m=PocketMarkMovie(folder);a=PocketMarkSession(m.Source,file);
t.verifyFalse(isfile(file)); settings=displaySettings();
note="  dark, ""spot"" — μ"+newline+"second line  ";
id=a.apply([],3,5,9,3,settings,note);
created=a.Marks.MarkedUTC(1);firstChange=a.Metadata.FirstChangedUTC;
d=settings;d.Mode="original";a.apply([],1,2,1,7,d,"001");
expected=a.Marks; t.verifyEqual(expected.Note(1),note);
b=PocketMarkSession(m.Source,file);
t.verifyEqual(b.Marks,expected);t.verifyEqual(b.Marks{1,{'FirstFrame','LastFrame','X','Y'}},[3 5 9 3]);
t.verifyEqual(b.Marks.Display,["running_mean_ratio";"original"]);
t.verifyEqual(b.Marks.Note,[note;"001"]);
meta=jsondecode(fileread(fullfile(fileparts(file),'marks.json')));
t.verifyEqual(meta.Movie,m.Source);t.verifyEqual(meta.FirstChangedUTC,firstChange);
t.verifyEqual(meta.LastChangedUTC,a.Metadata.LastChangedUTC);
v=getOxygenPipelineVersion();t.verifyEqual(meta.Software.Version,v.Version);t.verifyEqual(meta.Software.SourceCommit,v.SourceCommit);
for k=1:2
    t.verifyEqual(meta.Movie.Files(k).SHA256,oxygenFileSHA256(fullfile(folder,meta.Movie.Files(k).Name)));
end
b.apply(id,2,5,8,4,d,"");t.verifyEqual(b.Marks.MarkedUTC(1),created);
t.verifyEqual(b.Metadata.FirstChangedUTC,firstChange);
t.verifyError(@()a.remove(id),'MarkPockets:Stale');
b.remove(2);b.remove(id);
c=PocketMarkSession(m.Source,file);t.verifyEmpty(c.Marks);
t.verifyEqual(c.apply([],1,1,1,1,d,""),3);
t.verifyEqual(PocketMarkSession(m.Source,file).Marks.Note,"");
t.verifyEqual(sort(string({dir(fullfile(folder,'*.tif')).name})),["part10.tif","part2.tif"]);
contents=dir(folder);t.verifyEqual(nnz(~[contents.isdir]),2);
end

function testDifferentMovieRefused(t)
[folder,file]=fixture(t);m=PocketMarkMovie(folder);s=PocketMarkSession(m.Source,file);
s.apply([],3,5,9,3,displaySettings(),"original source");
before=oxygenFileSHA256(file);
reversed=PocketMarkMovie(fullfile(string(folder),["part10.tif","part2.tif"]));
t.verifyError(@()PocketMarkSession(reversed.Source,file),'MarkPockets:DifferentMovie');
path=fullfile(folder,'part10.tif');imwrite(uint16(ones(7,12)),path);
for i=2:3,imwrite(uint16(ones(7,12)),path,'WriteMode','append');end
other=PocketMarkMovie(folder);
t.verifyError(@()PocketMarkSession(other.Source,file),'MarkPockets:DifferentMovie');
t.verifyEqual(oxygenFileSHA256(file),before);
end

function testRepositoryAndInterruptedSave(t)
[folder,file]=fixture(t);m=PocketMarkMovie(folder);
root=fileparts(fileparts(which('markPocketsByEye')));
t.verifyError(@()PocketMarkSession(m.Source,fullfile(root,'marks.csv')),'MarkPockets:Repository');
s=PocketMarkSession(m.Source,file);s.apply([],3,5,9,3,displaySettings(),"recover");
movefile(file,fullfile(fileparts(file),s.Metadata.StagedCSV));
reopened=PocketMarkSession(m.Source,file);t.verifyEqual(reopened.Marks,s.Marks);
end

function testDesktopAddThroughButtons(t)
[folder,file]=fixture(t);fig=markPocketsByEye(folder,file);t.addTeardown(@()delete(fig));
t.verifyEqual(string(fig.Visible),"on");img=findobj(fig,'Tag','MovieImage');
slider=findobj(fig,'Tag','FrameSlider');slider.Value=3;slider.ValueChangedFcn(slider,[]);
t.verifyEqual(img.CData(3,9),uint16(40));
img.ButtonDownFcn(img,struct('IntersectionPoint',[9 3 0]));
press(fig,'Step1');press(fig,'Step1');t.verifyEqual(slider.Value,5);press(fig,'SetLast');
note=findobj(fig,'Tag','MarkNote');note.Value='dark spot';press(fig,'SaveMark');
m=PocketMarkMovie(folder);s=PocketMarkSession(m.Source,file);
t.verifyEqual(s.Marks{1,{'FirstFrame','LastFrame','X','Y'}},[3 5 9 3]);
t.verifyEqual(s.Marks.Display,"original");t.verifyEqual(s.Marks.Note,"dark spot");
press(fig,'NewMark');slider.Value=3;slider.ValueChangedFcn(slider,[]);
ax=img.Parent;t.verifyEqual(numel(findobj(ax,'Type','line','Marker','o')),1);
press(fig,'Step-10');t.verifyEmpty(findobj(ax,'Type','line','Marker','o'));
list=findobj(fig,'Tag','MarkList');list.Value=1;list.ValueChangedFcn(list,[]);
note.Value='edited';press(fig,'SaveMark');
t.verifyEqual(PocketMarkSession(m.Source,file).Marks.Note,"edited");
% The next centre click records the ratio display and the entered acquisition rate.
press(fig,'NewMark');hz=findobj(fig,'Tag','FramesPerSecond');hz.Value='1';
mode=findobj(fig,'Tag','Display');mode.Value='Running-mean ratio';mode.ValueChangedFcn(mode,[]);
t.verifyEqual(img.CData(3,9),40/70,'AbsTol',1e-14);
img.ButtonDownFcn(img,struct('IntersectionPoint',[9 3 0]));press(fig,'SaveMark');
s=PocketMarkSession(m.Source,file);t.verifyEqual(s.Marks.Display(2),"running_mean_ratio");
t.verifyEqual(s.Marks{2,{'WindowSeconds','FramesPerSecond'}},[60 1]);
end
function press(fig,tag)
b=findobj(fig,'Tag',tag);b.ButtonPushedFcn(b,[]);
end
