function output = computeEPSIProjection(spectrum, firstLayer, lastLayer, options)
%COMPUTEEPSIPROJECTION Select spatial layers, window, and form an F2 projection.

    arguments
        spectrum {mustBeNumeric, mustBeNonempty}
        firstLayer (1,1) double {mustBeFinite, mustBePositive}
        lastLayer (1,1) double {mustBeFinite, mustBePositive}
        options.SpatialWindow (1,:) char = 'Uniform'
        options.SpatialParameter (1,1) double {mustBeFinite} = 0.5
        options.NormalizeSpatialWeights (1,1) logical = true
        options.F2Window (1,:) char = 'None'
        options.F2Parameter (1,1) double {mustBeFinite} = 0
        options.SwF2 (1,1) double {mustBeFinite, mustBePositive} = 1
        options.ProjectionMode (1,:) char = 'Sum'
    end

    spectrum = double(spectrum);
    if ~ismatrix(spectrum) || any(~isfinite(real(spectrum(:)))) || ...
            any(~isfinite(imag(spectrum(:))))
        error('spectrum must be a finite two-dimensional numeric matrix.');
    end

    nF1 = size(spectrum, 1);
    nF2 = size(spectrum, 2);
    firstLayer = round(firstLayer);
    lastLayer = round(lastLayer);
    if firstLayer > lastLayer || lastLayer > nF1
        error('Layer range must satisfy 1 <= firstLayer <= lastLayer <= %d.', nF1);
    end

    layerIndices = firstLayer:lastLayer;
    spatialWeights = makeSpatialWindow(numel(layerIndices), ...
        options.SpatialWindow, options.SpatialParameter);
    if options.NormalizeSpatialWeights
        spatialWeights = spatialWeights .* (numel(spatialWeights) / sum(spatialWeights));
    end

    selected = spectrum(layerIndices, :);
    rawProjection = sum(selected, 1);
    spatialProjection = sum(selected .* spatialWeights(:), 1);
    if strcmpi(options.ProjectionMode, 'Mean')
        rawProjection = rawProjection ./ numel(layerIndices);
        spatialProjection = spatialProjection ./ numel(layerIndices);
    elseif ~strcmpi(options.ProjectionMode, 'Sum')
        error('ProjectionMode must be ''Sum'' or ''Mean''.');
    end

    realProjection = isreal(spatialProjection);
    if realProjection
        timeBeforeF2Window = projectionToFID(spatialProjection);
    else
        timeBeforeF2Window = ifft(ifftshift(spatialProjection));
    end
    f2Weights = makeF2Window(nF2, options.F2Window, ...
        options.F2Parameter, options.SwF2);
    timeData = timeBeforeF2Window .* f2Weights;
    projection = fftshift(fft(timeData));
    complexProjection = projection;
    if realProjection
        projection = real(projection);
    end

    output = struct();
    output.firstLayer = firstLayer;
    output.lastLayer = lastLayer;
    output.layerIndices = layerIndices;
    output.spatialWeights = spatialWeights;
    output.f2Weights = f2Weights;
    output.rawProjection = rawProjection;
    output.spatialProjection = spatialProjection;
    output.projection = projection;
    output.complexProjection = complexProjection;
    output.timeBeforeF2Window = timeBeforeF2Window;
    output.timeData = timeData;
    output.spatialWindow = options.SpatialWindow;
    output.spatialParameter = options.SpatialParameter;
    output.f2Window = options.F2Window;
    output.f2Parameter = options.F2Parameter;
    output.projectionMode = options.ProjectionMode;
end

function weights = makeSpatialWindow(count, windowName, parameter)
    if count == 1
        weights = 1;
        return;
    end
    x = linspace(0, 1, count);
    switch lower(strtrim(windowName))
        case 'uniform'
            weights = ones(1, count);
        case 'hann'
            weights = 0.5 - 0.5 .* cos(2 .* pi .* x);
        case 'hamming'
            weights = 0.54 - 0.46 .* cos(2 .* pi .* x);
        case 'tukey'
            alpha = min(1, max(0, parameter));
            weights = tukeyWeights(x, alpha);
        case 'gaussian'
            sigma = min(1, max(0.02, parameter));
            weights = exp(-0.5 .* ((x - 0.5) ./ sigma).^2);
        otherwise
            error('Unknown spatial window: %s', windowName);
    end
    if sum(weights) <= eps
        weights = ones(1, count);
    end
end

function weights = tukeyWeights(x, alpha)
    if alpha <= 0
        weights = ones(size(x));
        return;
    elseif alpha >= 1
        weights = 0.5 - 0.5 .* cos(2 .* pi .* x);
        return;
    end

    weights = ones(size(x));
    left = x < alpha / 2;
    right = x > 1 - alpha / 2;
    weights(left) = 0.5 .* (1 + cos(pi .* (2 .* x(left) ./ alpha - 1)));
    weights(right) = 0.5 .* (1 + cos(pi .* ...
        (2 .* x(right) ./ alpha - 2 ./ alpha + 1)));
end

function weights = makeF2Window(count, windowName, parameter, swF2)
    if count == 1
        weights = 1;
        return;
    end
    normalizedTime = (0:(count - 1)) ./ (count - 1);
    switch lower(strtrim(windowName))
        case 'none'
            weights = ones(1, count);
        case 'exponential'
            lineBroadeningHz = max(0, parameter);
            timeSeconds = (0:(count - 1)) ./ swF2;
            weights = exp(-pi .* lineBroadeningHz .* timeSeconds);
        case 'gaussian'
            sigma = min(1, max(0.02, parameter));
            weights = exp(-0.5 .* (normalizedTime ./ sigma).^2);
        case 'cosine-bell'
            exponentValue = min(8, max(0.1, parameter));
            weights = cos((pi / 2) .* normalizedTime) .^ exponentValue;
        case 'sinc'
            scale = min(4, max(0.1, parameter));
            weights = normalizedSinc(scale .* normalizedTime);
        otherwise
            error('Unknown F2 window: %s', windowName);
    end
end

function values = normalizedSinc(x)
    values = ones(size(x));
    nonzero = abs(x) > eps;
    values(nonzero) = sin(pi .* x(nonzero)) ./ (pi .* x(nonzero));
end
