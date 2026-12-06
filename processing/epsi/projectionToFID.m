function [timeData, info] = projectionToFID(projection)
%PROJECTIONTOFID Construct a causal complex FID for a displayed real spectrum.
% The omitted quadrature is the discrete Hilbert partner, not acquired phase.
    arguments
        projection {mustBeNumeric, mustBeVector, mustBeNonempty}
    end
    projection = double(projection(:).');
    if ~isreal(projection) || any(~isfinite(projection))
        error('projection must be the finite real curve displayed in the GUI.');
    end
    n = numel(projection);
    twoSided = ifft(ifftshift(projection));
    causalWeights = zeros(1, n);
    causalWeights(1) = 1;
    causalWeights(2:floor((n + 1) / 2)) = 2;
    if mod(n, 2) == 0
        causalWeights(n / 2 + 1) = 1;
    end
    timeData = twoSided .* causalWeights;
    reconstructed = real(fftshift(fft(timeData)));
    info = struct('spectralPoints', n, ...
        'positiveTimePoints', floor(n / 2) + 1, ...
        'relativeError', norm(reconstructed - projection) / max(norm(projection), eps), ...
        'quadrature', 'Hilbert reconstruction of the displayed real projection');
end
