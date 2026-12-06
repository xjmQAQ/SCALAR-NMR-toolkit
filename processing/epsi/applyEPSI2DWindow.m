function output = applyEPSI2DWindow(timeData, options)
%APPLYEPSI2DWINDOW Apply separable F1/F2 time-domain windows to EPSI data.

    arguments
        timeData {mustBeNumeric, mustBeNonempty}
        options.Fn1 (1,1) double {mustBeInteger, mustBePositive} = size(timeData, 1)
        options.Fn2 (1,1) double {mustBeInteger, mustBePositive} = size(timeData, 2)
        options.SwF1 (1,1) double {mustBeFinite, mustBePositive} = 8012.82051282
        options.SwF2 (1,1) double {mustBeFinite, mustBePositive} = 1
        options.F1Window (1,:) char = 'None'
        options.F1Parameter (1,1) double {mustBeFinite} = 0
        options.F2Window (1,:) char = 'None'
        options.F2Parameter (1,1) double {mustBeFinite} = 0
    end

    if ~ismatrix(timeData) || any(~isfinite(real(timeData(:)))) || ...
            any(~isfinite(imag(timeData(:))))
        error('timeData must be a finite two-dimensional numeric matrix.');
    end

    timeData = double(timeData);
    f1Weights = makeTimeWindow(size(timeData, 1), options.F1Window, ...
        options.F1Parameter, options.SwF1).';
    f2Weights = makeTimeWindow(size(timeData, 2), options.F2Window, ...
        options.F2Parameter, options.SwF2);
    windowedTimeData = timeData .* f1Weights .* f2Weights;
    complexSpectrum = fftshift(fft2(windowedTimeData.', ...
        options.Fn2, options.Fn1)).';

    output = struct();
    output.timeData = windowedTimeData;
    output.complexSpectrum = complexSpectrum;
    output.f1Weights = f1Weights;
    output.f2Weights = f2Weights;
    output.f1Window = options.F1Window;
    output.f1Parameter = options.F1Parameter;
    output.f2Window = options.F2Window;
    output.f2Parameter = options.F2Parameter;
end

function weights = makeTimeWindow(count, windowName, parameter, spectralWidth)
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
            timeSeconds = (0:(count - 1)) ./ spectralWidth;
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
            error('Unknown time-domain window: %s', windowName);
    end
end

function values = normalizedSinc(x)
    values = ones(size(x));
    nonzero = abs(x) > eps;
    values(nonzero) = sin(pi .* x(nonzero)) ./ (pi .* x(nonzero));
end
