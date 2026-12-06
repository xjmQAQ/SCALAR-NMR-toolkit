function result = rephaseEPSIResult(result, params)
%REPHASEEPSIRESULT Update phase-sensitive displays without decoding the fid again.

    required = {'ComplexSigPlus', 'ComplexSigMinus', 'ComplexSigSum'};
    for index = 1:numel(required)
        if ~isfield(result, required{index})
            error('Result does not contain complex spectra. Press Process first.');
        end
    end

    manualDegrees = [params.phase0Degrees, ...
        params.phase1F1Degrees, params.phase1F2Degrees];
    enabled = strcmpi(params.spectrumMode, 'phase-sensitive');
    result = updateOne(result, 'Plus', manualDegrees, enabled, params.autoPhase);
    result = updateOne(result, 'Minus', manualDegrees, enabled, params.autoPhase);
    result = updateOne(result, 'Sum', manualDegrees, enabled, params.autoPhase);
    result.params.spectrumMode = params.spectrumMode;
    result.params.autoPhase = params.autoPhase;
    result.params.phase0Degrees = params.phase0Degrees;
    result.params.phase1F1Degrees = params.phase1F1Degrees;
    result.params.phase1F2Degrees = params.phase1F2Degrees;
end

function result = updateOne(result, suffix, manualDegrees, enabled, useAutomatic)
    complexField = ['ComplexSig' suffix];
    infoField = ['phaseInfo' suffix];
    automaticDegrees = [0, 0, 0];
    if enabled && useAutomatic && isfield(result, infoField)
        automaticDegrees = result.(infoField).automaticDegrees;
    end
    if enabled
        totalDegrees = automaticDegrees + manualDegrees;
    else
        totalDegrees = [0, 0, 0];
    end
    corrected = applyPhasePlane(result.(complexField), totalDegrees);
    realSpectrum = real(corrected);

    result.(['PhaseComplexSig' suffix]) = corrected;
    result.(['PhaseSig' suffix]) = realSpectrum;
    result.(['phaseProjection' suffix 'F2']) = sum(realSpectrum, 1);
    result.(['varian' suffix 'PhaseSensitive']) = ifft2(ifftshift(corrected.')).';

    magnitude = abs(corrected);
    threshold = localQuantile(magnitude(:), 0.9);
    mask = magnitude >= threshold & isfinite(magnitude);
    denominator = sum(abs(corrected(mask)).^2);
    if denominator <= eps
        imaginaryFraction = 0;
    else
        imaginaryFraction = sum(imag(corrected(mask)).^2) / denominator;
    end
    result.(infoField) = struct( ...
        'enabled', enabled, ...
        'automaticDegrees', automaticDegrees, ...
        'manualDegrees', manualDegrees, ...
        'totalDegrees', totalDegrees, ...
        'imaginaryFraction', imaginaryFraction);
end

function corrected = applyPhasePlane(spectrum, phaseDegrees)
    f1Axis = linspace(-0.5, 0.5, size(spectrum, 1)).';
    f2Axis = linspace(-0.5, 0.5, size(spectrum, 2));
    phaseRadians = deg2rad(phaseDegrees(1) ...
        + phaseDegrees(2) .* f1Axis ...
        + phaseDegrees(3) .* f2Axis);
    corrected = spectrum .* exp(1i .* phaseRadians);
end

function value = localQuantile(values, probability)
    values = sort(values(:));
    if isempty(values)
        value = 0;
        return;
    end
    index = max(1, min(numel(values), round(probability * numel(values))));
    value = values(index);
end
