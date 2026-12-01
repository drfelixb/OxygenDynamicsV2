function same=boiBatchSameRequest(a,b)
%BOIBATCHSAMEREQUEST Compare the existing immutable scientific request fields.
fields={'Schema','Options','Sources','Context','AnalysisParams','InputReview'};
same=isstruct(a)&&isscalar(a)&&isstruct(b)&&isscalar(b)&&all(isfield(a,fields))&&all(isfield(b,fields));
if ~same,return;end
if isfield(a,'SourceIdentity')||isfield(b,'SourceIdentity')
    same=isfield(a,'SourceIdentity')&&isfield(b,'SourceIdentity')&&isequaln(a.SourceIdentity,b.SourceIdentity);
    if ~same,return;end
    if xor(isempty(a.InputReview.RawSHA256),isempty(b.InputReview.RawSHA256))
        if isempty(a.InputReview.RawSHA256),a=boiBindRecordingRequest(a,{b.Sources.SHA256});
        else,b=boiBindRecordingRequest(b,{a.Sources.SHA256});end
    end
end
for k=1:numel(fields)
    same=same&&isequaln(a.(fields{k}),b.(fields{k}));
end
end
