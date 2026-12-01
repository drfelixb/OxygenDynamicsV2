function [raw,detection,peer]=makeBOIPairDepthMovies(root)
source=fullfile(root,'oxygen'); mkdir(source);
raw=fullfile(source,'preserved.tif'); detection=fullfile(source,'denoised.tif');
peerFolder=fullfile(root,'fluorescence'); mkdir(peerFolder);
peer=fullfile(peerFolder,'peer.tif');
[x,y]=meshgrid(1:160);
spot=(x-80).^2+(y-80).^2<=14^2;
noise=RandStream('mt19937ar','Seed',16);
for frame=1:112
    active=frame<=9 || (frame>=39 && frame<=47) || (frame>=57 && frame<=66) || (frame>=93 && frame<=101);
    detectFrame=uint16(2000+randi(noise,41,160,160)-21-800*spot*active);
    % A rising raw background makes the last detection a negative signed depth.
    rawFrame=uint16(2000+2*frame-400*spot*(active && frame<90));
    peerFrame=repmat(uint16(800+frame),160,160);
    mode='append'; if frame==1, mode='overwrite'; end
    imwrite(rawFrame,raw,'WriteMode',mode);
    imwrite(detectFrame,detection,'WriteMode',mode);
    imwrite(peerFrame,peer,'WriteMode',mode);
end
end
