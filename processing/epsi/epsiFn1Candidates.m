function values = epsiFn1Candidates(initialFn1)
%EPSIFN1CANDIDATES Search within +/-25 of the supplied fn1, in five-point bins.
    validateattributes(initialFn1, {'numeric'}, ...
        {'scalar', 'real', 'finite', 'integer', 'positive'}, mfilename, 'initialFn1');
    initialFn1 = double(initialFn1);
    first = 5 * ceil(max(1, initialFn1 - 25) / 5);
    last = 5 * floor((initialFn1 + 25) / 5);
    % Retain the supplied value even when it is not a multiple of five.
    values = unique([first:5:last, initialFn1]);
end
