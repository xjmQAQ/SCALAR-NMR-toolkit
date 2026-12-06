function result = processEPSIData(inputFidFolder, params)
%PROCESSEPSIDATA Decode EPSI +Ga/-Ga data without apodization.
%
% result = processEPSIData(inputFidFolder, params)
%
% Required params fields:
%   np1, np2, fn1, fn2, Ta
%
% Optional params fields:
%   block, step, plusOffset, minusOffset, receiverDelay,
%   gradientDeadTime, autoShearAlign, sumPlusShift, sumPhaseCorrect,
%   spectrumMode, autoPhase, phase0Degrees, phase1F1Degrees,
%   phase1F2Degrees

    arguments
        inputFidFolder (1,:) char
        params struct
    end

    params = fillDefaults(params);
    inputFidBase = stripFidSuffix(inputFidFolder);
    [re, im, ~, nblocks] = load_fid(inputFidBase, params.block, 1);
    if params.block > nblocks
        error('Requested block %d, but input only has %d block(s).', params.block, nblocks);
    end

    signal1D = complex(re(:, 1), im(:, 1)).';
    [dwellTime, acquisitionSw] = readAcquisitionDwell(inputFidFolder);
    receiverDelayPoints = round(params.receiverDelay / dwellTime);
    signal1D = leftShiftFID(signal1D, receiverDelayPoints);
    dataPlusDisplay = decodeEPSIMatrix(signal1D, params.np1, params.np2, params.step, params.plusOffset);
    dataMinusDisplay = decodeEPSIMatrix(signal1D, params.np1, params.np2, params.step, params.minusOffset);

    dataPlusRaw = prepareReadout(dataPlusDisplay(1:2:end, :), params.fn1);
    dataMinusRaw = prepareReadout(dataMinusDisplay(2:2:end, :), params.fn1);
    if params.autoShearAlign
        [dataPlusForDisplay, plusShearSlope, plusShearConfidence] = shearReadout(dataPlusRaw);
        [dataMinusForDisplay, minusShearSlope, minusShearConfidence] = shearReadout(dataMinusRaw);
        alignmentBefore = profileCorrelation(dataPlusForDisplay, dataMinusForDisplay);
        estimatedAlignmentShift = estimateProfileShift( ...
            mean(abs(dataPlusForDisplay), 1), mean(abs(dataMinusForDisplay), 1));
        candidatePlus = shiftReadoutLinear(dataPlusForDisplay, estimatedAlignmentShift);
        candidateAlignment = profileCorrelation(candidatePlus, dataMinusForDisplay);
        if candidateAlignment <= alignmentBefore
            estimatedAlignmentShift = 0;
        end
    else
        dataPlusForDisplay = dataPlusRaw;
        dataMinusForDisplay = dataMinusRaw;
        plusShearSlope = 0;
        minusShearSlope = 0;
        plusShearConfidence = 0;
        minusShearConfidence = 0;
        estimatedAlignmentShift = 0;
        alignmentBefore = profileCorrelation(dataPlusForDisplay, dataMinusForDisplay);
    end
    appliedAlignmentShift = estimatedAlignmentShift + params.sumPlusShift;
    dataPlusForSum = shiftReadoutLinear(dataPlusForDisplay, appliedAlignmentShift);
    dataMinusForSum = dataMinusForDisplay;
    alignmentAfter = profileCorrelation(dataPlusForSum, dataMinusForSum);
    [dataPlusForSum, complexGain] = matchComplexGain( ...
        dataPlusForSum, dataMinusForSum, params.sumPhaseCorrect);
    [dataSum, plusWeight, minusWeight] = noiseWeightedSum(dataPlusForSum, dataMinusForSum);
    sumPhaseRadians = angle(complexGain);

    complexSigPlus = complexSpectrum2D(dataPlusForDisplay, params.fn2, params.fn1);
    complexSigMinus = complexSpectrum2D(dataMinusForDisplay, params.fn2, params.fn1);
    complexSigSum = complexSpectrum2D(dataSum, params.fn2, params.fn1);
    sigPlus = abs(complexSigPlus);
    sigMinus = abs(complexSigMinus);
    sigSum = abs(complexSigSum);

    phaseSensitiveEnabled = strcmpi(params.spectrumMode, 'phase-sensitive');
    [phaseComplexPlus, phaseInfoPlus] = phaseSensitiveSpectrum( ...
        complexSigPlus, params, phaseSensitiveEnabled);
    [phaseComplexMinus, phaseInfoMinus] = phaseSensitiveSpectrum( ...
        complexSigMinus, params, phaseSensitiveEnabled);
    [phaseComplexSum, phaseInfoSum] = phaseSensitiveSpectrum( ...
        complexSigSum, params, phaseSensitiveEnabled);
    phaseSigPlus = real(phaseComplexPlus);
    phaseSigMinus = real(phaseComplexMinus);
    phaseSigSum = real(phaseComplexSum);

    result = struct();
    result.inputFidFolder = inputFidFolder;
    result.inputFidBase = inputFidBase;
    result.nblocks = nblocks;
    result.params = params;
    result.actualSamplingPointsF1 = params.np1 / 2;
    result.fn1Sum = params.fn1;
    result.dwellTime = dwellTime;
    result.acquisitionSw = acquisitionSw;
    result.receiverDelayPoints = receiverDelayPoints;
    result.effectiveTa = params.Ta + params.gradientDeadTime;
    % Ta and the gradient switching dead time define only the F2 sampling
    % interval and metadata. No apodization is applied.
    result.swF2 = 1 / (2 * result.effectiveTa);
    result.dataPlus = dataPlusRaw;
    result.dataMinus = dataMinusRaw;
    result.dataPlusForDisplay = dataPlusForDisplay;
    result.dataMinusForDisplay = dataMinusForDisplay;
    result.dataPlusForSum = dataPlusForSum;
    result.dataMinusForSum = dataMinusForSum;
    result.dataSum = dataSum;
    result.varianPlus = dataPlusForDisplay.';
    result.varianPlusOffset = dataPlusForDisplay.';
    result.varianMinus = dataMinusForDisplay.';
    result.varianSum = dataSum.';
    result.varianPlusPhaseSensitive = spectrumToVarianTime( ...
        phaseComplexPlus, size(dataPlusForDisplay, 1));
    result.varianMinusPhaseSensitive = spectrumToVarianTime( ...
        phaseComplexMinus, size(dataMinusForDisplay, 1));
    result.varianSumPhaseSensitive = spectrumToVarianTime( ...
        phaseComplexSum, size(dataSum, 1));
    result.sumPhaseRadians = sumPhaseRadians;
    result.sumComplexGain = complexGain;
    result.plusWeight = plusWeight;
    result.minusWeight = minusWeight;
    result.plusShearSlope = plusShearSlope;
    result.minusShearSlope = minusShearSlope;
    result.plusShearConfidence = plusShearConfidence;
    result.minusShearConfidence = minusShearConfidence;
    result.estimatedAlignmentShift = estimatedAlignmentShift;
    result.appliedAlignmentShift = appliedAlignmentShift;
    result.alignmentBefore = alignmentBefore;
    result.alignmentAfter = alignmentAfter;
    result.SigPlus = sigPlus;
    result.SigMinus = sigMinus;
    result.SigSum = sigSum;
    result.ComplexSigPlus = complexSigPlus;
    result.ComplexSigMinus = complexSigMinus;
    result.ComplexSigSum = complexSigSum;
    result.PhaseComplexSigPlus = phaseComplexPlus;
    result.PhaseComplexSigMinus = phaseComplexMinus;
    result.PhaseComplexSigSum = phaseComplexSum;
    result.PhaseSigPlus = phaseSigPlus;
    result.PhaseSigMinus = phaseSigMinus;
    result.PhaseSigSum = phaseSigSum;
    result.phaseInfoPlus = phaseInfoPlus;
    result.phaseInfoMinus = phaseInfoMinus;
    result.phaseInfoSum = phaseInfoSum;
    result.projectionPlusF2 = sum(sigPlus, 1);
    result.projectionMinusF2 = sum(sigMinus, 1);
    result.projectionSumF2 = sum(sigSum, 1);
    result.phaseProjectionPlusF2 = sum(phaseSigPlus, 1);
    result.phaseProjectionMinusF2 = sum(phaseSigMinus, 1);
    result.phaseProjectionSumF2 = sum(phaseSigSum, 1);
end

function params = fillDefaults(params)
    params = defaultField(params, 'np1', 150);
    params = defaultField(params, 'np2', 256);
    params = defaultField(params, 'fn1', 5 * round((params.np1 / 2) / 5));
    params.fn1 = max(1, round(params.fn1));
    params = defaultField(params, 'fn2', 1024);
    params = defaultField(params, 'Ta', 400e-6);
    params = defaultField(params, 'receiverDelay', 0);
    params = defaultField(params, 'gradientDeadTime', 0);
    params = defaultField(params, 'block', 1);
    params = defaultField(params, 'step', 151);
    params = defaultField(params, 'plusOffset', 0);
    params = defaultField(params, 'minusOffset', 0);
    params = defaultField(params, 'sumPlusShift', 0);
    params = defaultField(params, 'sumPhaseCorrect', true);
    params = defaultField(params, 'autoShearAlign', true);
    params = defaultField(params, 'spectrumMode', 'magnitude');
    params = defaultField(params, 'autoPhase', true);
    params = defaultField(params, 'phase0Degrees', 0);
    params = defaultField(params, 'phase1F1Degrees', 0);
    params = defaultField(params, 'phase1F2Degrees', 0);
end

function prepared = prepareReadout(data, outputLength)
    sourceLength = size(data, 2);
    if outputLength <= sourceLength
        prepared = data(:, 1:outputLength);
    else
        prepared = zeroPadReadout(data, outputLength);
    end
end

function params = defaultField(params, name, value)
    if ~isfield(params, name) || isempty(params.(name))
        params.(name) = value;
    end
end

function data = decodeEPSIMatrix(signal1D, np1, np2, step, offset)
    nRows = 4 * np2;
    needed = (nRows - 1) * step + np1 + offset;
    if numel(signal1D) < needed
        error('Input block is too short. Need %d complex points, found %d.', needed, numel(signal1D));
    end

    data = zeros(nRows, np1);
    for m = 1:nRows
        first = (m - 1) * step + 1 + offset;
        last = first + np1 - 1;
        data(m, :) = signal1D(first:last);
    end
    data(2:2:end, :) = fliplr(data(2:2:end, :));
end

function sig = complexSpectrum2D(data, fn2, fn1)
    sig = fftshift(fft2(data, fn2, fn1)).';
end

function [corrected, info] = phaseSensitiveSpectrum(spectrum, params, enabled)
    automaticDegrees = [0, 0, 0];
    if enabled && params.autoPhase
        automaticDegrees = estimatePhasePlane(spectrum);
    end
    manualDegrees = [params.phase0Degrees, ...
        params.phase1F1Degrees, params.phase1F2Degrees];
    if enabled
        totalDegrees = automaticDegrees + manualDegrees;
    else
        totalDegrees = [0, 0, 0];
    end
    corrected = applyPhasePlane(spectrum, totalDegrees);
    magnitude = abs(corrected);
    threshold = localQuantile(magnitude(:), 0.9);
    mask = magnitude >= threshold & isfinite(magnitude);
    if nnz(mask) < 10
        mask = isfinite(magnitude);
    end
    denominator = sum(abs(corrected(mask)).^2);
    if denominator <= eps
        imaginaryFraction = 0;
    else
        imaginaryFraction = sum(imag(corrected(mask)).^2) / denominator;
    end
    info = struct( ...
        'enabled', enabled, ...
        'automaticDegrees', automaticDegrees, ...
        'manualDegrees', manualDegrees, ...
        'totalDegrees', totalDegrees, ...
        'imaginaryFraction', imaginaryFraction);
end

function phaseDegrees = estimatePhasePlane(spectrum)
    magnitude = abs(spectrum);
    threshold = localQuantile(magnitude(:), 0.94);
    mask = magnitude >= threshold & isfinite(magnitude) & isfinite(spectrum);
    [rowIndex, columnIndex] = find(mask);
    if numel(rowIndex) < 12
        phaseDegrees = [0, 0, 0];
        return;
    end

    selected = spectrum(mask);
    selectedMagnitude = magnitude(mask);
    if numel(selected) > 5000
        [~, order] = sort(selectedMagnitude, 'descend');
        order = order(1:5000);
        selected = selected(order);
        selectedMagnitude = selectedMagnitude(order);
        rowIndex = rowIndex(order);
        columnIndex = columnIndex(order);
    end
    xF1 = normalizedAxis(rowIndex, size(spectrum, 1));
    xF2 = normalizedAxis(columnIndex, size(spectrum, 2));
    weights = selectedMagnitude.^2;
    weights = weights ./ max(sum(weights), eps);

    p0 = -0.5 * angle(sum(weights .* selected.^2));
    if sum(weights .* real(selected .* exp(1i * p0))) < 0
        p0 = p0 + pi;
    end
    maxSlope = 8 * pi;
    starts = [
        p0, 0, 0
        p0, pi, 0
        p0, -pi, 0
        p0, 0, pi
        p0, 0, -pi
    ];
    options = optimset('Display', 'off', 'MaxIter', 220, ...
        'MaxFunEvals', 700, 'TolX', 1e-5, 'TolFun', 1e-7);
    best = starts(1, :);
    bestCost = phaseObjective(best, selected, weights, xF1, xF2, maxSlope);
    for index = 1:size(starts, 1)
        candidate = fminsearch(@(values) phaseObjective( ...
            values, selected, weights, xF1, xF2, maxSlope), ...
            starts(index, :), options);
        candidate(2:3) = max(-maxSlope, min(maxSlope, candidate(2:3)));
        cost = phaseObjective(candidate, selected, weights, xF1, xF2, maxSlope);
        if cost < bestCost
            best = candidate;
            bestCost = cost;
        end
    end
    rotated = selected .* exp(1i .* (best(1) + best(2) .* xF1 + best(3) .* xF2));
    [~, strongest] = max(selectedMagnitude);
    if real(rotated(strongest)) < 0
        best(1) = best(1) + pi;
    end
    phaseDegrees = rad2deg(best);
    phaseDegrees(1) = mod(phaseDegrees(1) + 180, 360) - 180;
end

function cost = phaseObjective(values, samples, weights, xF1, xF2, maxSlope)
    slopeExcess = max(0, abs(values(2:3)) - maxSlope);
    phase = values(1) + values(2) .* xF1 + values(3) .* xF2;
    rotated = samples .* exp(1i .* phase);
    energy = sum(weights .* abs(rotated).^2);
    cost = sum(weights .* imag(rotated).^2) / max(energy, eps) ...
        + 10 * sum((slopeExcess ./ maxSlope).^2) ...
        + 1e-6 * sum((values(2:3) ./ maxSlope).^2);
end

function values = normalizedAxis(indices, axisLength)
    if axisLength <= 1
        values = zeros(size(indices));
    else
        values = (double(indices) - 1) ./ (axisLength - 1) - 0.5;
    end
end

function corrected = applyPhasePlane(spectrum, phaseDegrees)
    f1Axis = linspace(-0.5, 0.5, size(spectrum, 1)).';
    f2Axis = linspace(-0.5, 0.5, size(spectrum, 2));
    phaseRadians = deg2rad(phaseDegrees(1) ...
        + phaseDegrees(2) .* f1Axis ...
        + phaseDegrees(3) .* f2Axis);
    corrected = spectrum .* exp(1i .* phaseRadians);
end

function timeData = spectrumToVarianTime(spectrum, ~)
    paddedTime = ifft2(ifftshift(spectrum.'));
    % Keep the complete fn2 inverse transform. Cropping after a linear
    % frequency-domain phase correction would discard fractional-shift tails
    % and the exported fid would no longer reproduce the displayed spectrum.
    timeData = paddedTime.';
end

function shifted = shiftReadoutLinear(data, shiftPoints)
    if abs(shiftPoints) <= eps
        shifted = data;
        return;
    end

    nPoints = size(data, 2);
    sampleAxis = 1:nPoints;
    shifted = zeros(size(data), 'like', data);
    for row = 1:size(data, 1)
        shifted(row, :) = interp1(sampleAxis, data(row, :), ...
            sampleAxis - shiftPoints, 'linear', 0);
    end
end

function [matched, gain] = matchComplexGain(source, target, doCorrect)
    if ~doCorrect
        matched = source;
        gain = 1;
        return;
    end

    jointMagnitude = abs(source) .* abs(target);
    threshold = localQuantile(jointMagnitude(:), 0.75);
    mask = jointMagnitude >= threshold;
    denominator = sum(abs(source(mask)).^2);
    if denominator <= eps
        gain = 1;
        matched = source;
    else
        gain = sum(conj(source(mask)) .* target(mask)) / denominator;
        if ~isfinite(gain) || abs(gain) <= eps
            gain = 1;
        end
        matched = source .* gain;
    end
end

function [combined, plusWeight, minusWeight] = noiseWeightedSum(plusData, minusData)
    plusNoise = estimateNoise(plusData);
    minusNoise = estimateNoise(minusData);
    inversePlusVariance = 1 / max(plusNoise^2, eps);
    inverseMinusVariance = 1 / max(minusNoise^2, eps);
    normalizer = inversePlusVariance + inverseMinusVariance;
    plusWeight = inversePlusVariance / normalizer;
    minusWeight = inverseMinusVariance / normalizer;
    combined = plusWeight .* plusData + minusWeight .* minusData;
end

function noise = estimateNoise(data)
    magnitude = abs(data(:));
    cutoff = localQuantile(magnitude, 0.5);
    samples = data(magnitude <= cutoff);
    if isempty(samples)
        samples = data(:);
    end
    noise = 1.4826 * median(abs(samples - median(samples)));
    if ~isfinite(noise) || noise <= eps
        noise = std(samples);
    end
    if ~isfinite(noise) || noise <= eps
        noise = 1;
    end
end

function [corrected, slope, confidence] = shearReadout(data)
    nRows = size(data, 1);
    centerRow = (nRows + 1) / 2;
    reference = median(abs(data), 1);
    sampleRows = unique(round(linspace(1, nRows, min(41, nRows))));
    shifts = zeros(size(sampleRows));
    correlations = zeros(size(sampleRows));
    for index = 1:numel(sampleRows)
        row = sampleRows(index);
        [shifts(index), correlations(index)] = estimateProfileShift(abs(data(row, :)), reference);
    end
    x = sampleRows - centerRow;
    reliable = correlations > max(0.15, median(correlations) / 2);
    if nnz(reliable) < 5
        slope = 0;
        confidence = 0;
        corrected = data;
        return;
    end
    fitCoefficients = polyfit(x(reliable), shifts(reliable), 1);
    slope = fitCoefficients(1);
    confidenceBefore = rowProfileConsistency(data, sampleRows(reliable));
    predictedShifts = slope .* ((1:nRows) - centerRow);
    corrected = zeros(size(data), 'like', data);
    for row = 1:nRows
        corrected(row, :) = shiftReadoutLinear(data(row, :), predictedShifts(row));
    end
    confidenceAfter = rowProfileConsistency(corrected, sampleRows);
    if confidenceAfter <= confidenceBefore || max(abs(predictedShifts)) > size(data, 2) / 3
        corrected = data;
        slope = 0;
        confidence = confidenceBefore;
    else
        confidence = confidenceAfter;
    end
end

function value = rowProfileConsistency(data, sampleRows)
    reference = median(abs(data), 1);
    correlations = zeros(size(sampleRows));
    for index = 1:numel(sampleRows)
        row = sampleRows(index);
        correlations(index) = normalizedDot( ...
            abs(data(row, :)) - median(abs(data(row, :))), ...
            reference - median(reference));
    end
    value = median(correlations);
end

function [bestShift, bestCorrelation] = estimateProfileShift(sourceProfile, targetProfile)
    sourceProfile = double(sourceProfile(:).');
    targetProfile = double(targetProfile(:).');
    sourceProfile = sourceProfile - median(sourceProfile);
    targetProfile = targetProfile - median(targetProfile);
    maxShift = max(2, min(25, floor(numel(sourceProfile) / 4)));
    shifts = -maxShift:maxShift;
    correlations = zeros(size(shifts));
    for index = 1:numel(shifts)
        shifted = shiftVector(sourceProfile, shifts(index));
        valid = shifted ~= 0;
        a = shifted(valid);
        b = targetProfile(valid);
        correlations(index) = normalizedDot(a, b);
    end
    [bestCorrelation, bestIndex] = max(correlations);
    bestShift = shifts(bestIndex);
    if bestIndex > 1 && bestIndex < numel(shifts)
        left = correlations(bestIndex - 1);
        middle = correlations(bestIndex);
        right = correlations(bestIndex + 1);
        denominator = left - 2 * middle + right;
        if abs(denominator) > eps
            bestShift = bestShift + 0.5 * (left - right) / denominator;
        end
    end
end

function shifted = shiftVector(values, shiftPoints)
    axisValues = 1:numel(values);
    shifted = interp1(axisValues, values, axisValues - shiftPoints, 'linear', 0);
end

function value = profileCorrelation(firstData, secondData)
    firstProfile = mean(abs(firstData), 1);
    secondProfile = mean(abs(secondData), 1);
    value = normalizedDot(firstProfile - median(firstProfile), ...
        secondProfile - median(secondProfile));
end

function value = normalizedDot(first, second)
    denominator = norm(first) * norm(second);
    if denominator <= eps
        value = 0;
    else
        value = real(sum(conj(first(:)) .* second(:)) / denominator);
    end
end

function shifted = leftShiftFID(signal, points)
    points = round(points);
    if points == 0
        shifted = signal;
    elseif abs(points) >= numel(signal)
        error('Receiver delay removes the complete FID.');
    elseif points > 0
        shifted = [signal((points + 1):end), zeros(1, points, 'like', signal)];
    else
        count = abs(points);
        shifted = [zeros(1, count, 'like', signal), signal(1:(end - count))];
    end
end

function [dwellTime, sw] = readAcquisitionDwell(inputFidFolder)
    folder = char(inputFidFolder);
    if ~endsWith(folder, '.fid', 'IgnoreCase', true)
        folder = [folder '.fid'];
    end
    sw = readProcparNumeric(fullfile(folder, 'procpar'), 'sw');
    if isempty(sw) || ~isfinite(sw) || sw <= 0
        error('Cannot determine the acquisition spectral width from procpar.');
    end
    dwellTime = 1 / sw;
end

function value = readProcparNumeric(procparPath, parameterName)
    value = [];
    fid = fopen(procparPath, 'r');
    if fid < 0
        return;
    end
    cleanup = onCleanup(@() fclose(fid));
    while ~feof(fid)
        header = strtrim(fgetl(fid));
        if startsWith(header, [parameterName ' '])
            valueLine = strtrim(fgetl(fid));
            tokens = sscanf(valueLine, '%f');
            if numel(tokens) >= 2
                value = tokens(2);
            end
            return;
        end
    end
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

function fidBase = stripFidSuffix(fidFolder)
    fidBase = char(fidFolder);
    if endsWith(fidBase, '.fid', 'IgnoreCase', true)
        fidBase = fidBase(1:end - 4);
    end
end
