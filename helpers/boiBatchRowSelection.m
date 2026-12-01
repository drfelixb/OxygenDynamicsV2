function [indices,reason]=boiBatchRowSelection(previous,indices,count)
% A click in another cell or a different traversal order keeps the reviewed set.
indices=unique(double(indices(:)'),'stable');
assert(all(isfinite(indices)&indices==fix(indices)&indices>=1&indices<=count), ...
    'OxygenDynamics:BatchSelection','Select existing row numbers.');
reason='';
if ~isequal(sort(indices(:)),sort(previous(:))),reason='the selected recordings changed';end
end
