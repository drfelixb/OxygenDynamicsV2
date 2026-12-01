function hash=oxygenStreamSHA256(source,destination)
% One sequential read, optionally writing the very same blocks to a new copy.
fid=fopen(source,'rb');
assert(fid>=0,'OxygenDynamics:MissingSource','Cannot read source file: %s',source);
closeSource=onCleanup(@()fclose(fid));
remaining=double(java.io.File(char(source)).length());
if nargin==2
    output=fopen(destination,'wb');
    assert(output>=0,'OxygenDynamics:RunCopyFailed','Cannot create %s.',destination);
    try
        hash=stream(fid,output,remaining);
    catch err
        fclose(output);rethrow(err)
    end
    assert(fclose(output)==0,'OxygenDynamics:RunCopyFailed','Cannot finish writing %s.',destination);
else
    hash=stream(fid,[],remaining);
end
end

function hash=stream(fid,output,remaining)
md=java.security.MessageDigest.getInstance('SHA-256');
while remaining>0
    count=min(remaining,8*1024*1024);
    block=fread(fid,count,'*uint8');
    assert(numel(block)==count,'OxygenDynamics:SourceReadFailed','Incomplete source read.');
    remaining=remaining-count;
    md.update(typecast(block,'int8'));
    if ~isempty(output)
        assert(fwrite(output,block,'uint8')==numel(block),'OxygenDynamics:RunCopyFailed','Incomplete copy.');
    end
end
[message,number]=ferror(fid);
assert(number==0,'OxygenDynamics:SourceReadFailed','Incomplete source read: %s',message);
hash=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
