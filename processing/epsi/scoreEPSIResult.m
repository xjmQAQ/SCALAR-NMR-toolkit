function score = scoreEPSIResult(result)
%SCOREEPSIRESULT Heuristic no-window EPSI quality score.
%
% The score rewards sharp, separated peaks and penalizes broad tails.  It is
% intentionally simple and toolbox-free so it can run on the spectrometer PC.

    sumMetrics = scoreSpectrum(result.SigSum);
    plusMetrics = scoreSpectrum(result.SigPlus);
    minusMetrics = scoreSpectrum(result.SigMinus);

    score = struct();
    score.total = sumMetrics.total + 0.35 * plusMetrics.total + 0.20 * minusMetrics.total ...
        - 2.0 * plusMetrics.tailRatio - 1.0 * minusMetrics.tailRatio;
    score.alignmentBefore = getResultField(result, 'alignmentBefore', 0);
    score.alignmentAfter = getResultField(result, 'alignmentAfter', 0);
    score.total = score.total + 8.0 * score.alignmentAfter ...
        + 4.0 * max(0, score.alignmentAfter - score.alignmentBefore);
    score.f2Fwhm = sumMetrics.f2Fwhm;
    score.f1Fwhm = sumMetrics.f1Fwhm;
    score.f2Separation = sumMetrics.f2Separation;
    score.f1Separation = sumMetrics.f1Separation;
    score.f2PeakCount = sumMetrics.f2PeakCount;
    score.f1PeakCount = sumMetrics.f1PeakCount;
    score.tailRatio = sumMetrics.tailRatio;
    score.plusTailRatio = plusMetrics.tailRatio;
    score.minusTailRatio = minusMetrics.tailRatio;
    score.snrLike = sumMetrics.snrLike;
    score.plusScore = plusMetrics.total;
    score.minusScore = minusMetrics.total;
    if isfield(result, 'sumPhaseRadians')
        score.sumPhaseRadians = result.sumPhaseRadians;
    else
        score.sumPhaseRadians = NaN;
    end
end

function value = getResultField(result, name, fallback)
    if isfield(result, name) && isfinite(result.(name))
        value = result.(name);
    else
        value = fallback;
    end
end

function metrics = scoreSpectrum(sig)
    sig = double(sig);
    sig(~isfinite(sig)) = 0;
    sig = sig - min(sig(:));

    f2Projection = sum(sig, 1);
    f1Projection = sum(sig, 2).';
    [f2Width, f2Separation, f2PeakCount] = projectionMetrics(f2Projection);
    [f1Width, f1Separation, f1PeakCount] = projectionMetrics(f1Projection);
    tailRatio = estimateTailRatio(sig);
    snrLike = robustPeakiness(f2Projection) + robustPeakiness(f1Projection);

    metrics = struct();
    metrics.total = snrLike ...
        + 2.0 * safeRatio(f2Separation, f2Width) ...
        + 2.0 * safeRatio(f1Separation, f1Width) ...
        + 4.0 * min(f2PeakCount, 4) ...
        + 4.0 * min(f1PeakCount, 4) ...
        - 3.0 * tailRatio ...
        - 0.25 * f2Width ...
        - 0.35 * f1Width ...
        - 35.0 * double(f1PeakCount < 2) ...
        - 15.0 * double(f2PeakCount < 2);
    metrics.f2Fwhm = f2Width;
    metrics.f1Fwhm = f1Width;
    metrics.f2Separation = f2Separation;
    metrics.f1Separation = f1Separation;
    metrics.f2PeakCount = f2PeakCount;
    metrics.f1PeakCount = f1PeakCount;
    metrics.tailRatio = tailRatio;
    metrics.snrLike = snrLike;
end

function [meanWidth, meanSeparation, peakCount] = projectionMetrics(y)
    y = double(y(:)).';
    y = y - min(y);
    if max(y) <= 0
        meanWidth = inf;
        meanSeparation = 0;
        peakCount = 0;
        return;
    end

    smoothY = smoothBox(y, 3);
    peaks = localMaxima(smoothY);
    if isempty(peaks)
        [~, peaks] = max(smoothY);
    end
    [~, order] = sort(smoothY(peaks), 'descend');
    peaks = peaks(order);
    peaks = keepSeparatedPeaks(peaks, smoothY, max(3, round(numel(y) / 80)), 6);
    peakCount = numel(peaks);

    widths = zeros(1, peakCount);
    for k = 1:peakCount
        widths(k) = fwhmAtPeak(smoothY, peaks(k));
    end
    widths = widths(isfinite(widths) & widths > 0);
    if isempty(widths)
        meanWidth = inf;
    else
        meanWidth = mean(widths);
    end

    if peakCount >= 2
        meanSeparation = median(diff(sort(peaks)));
    else
        meanSeparation = 0;
    end
end

function y = smoothBox(x, radius)
    radius = max(0, round(radius));
    if radius == 0
        y = x;
        return;
    end
    kernel = ones(1, 2 * radius + 1) / (2 * radius + 1);
    y = conv(x, kernel, 'same');
end

function idx = localMaxima(y)
    idx = find(y(2:end-1) > y(1:end-2) & y(2:end-1) >= y(3:end)) + 1;
    if isempty(idx)
        return;
    end
    cutoff = median(y) + 2.5 * madLike(y);
    idx = idx(y(idx) > cutoff);
end

function kept = keepSeparatedPeaks(peaks, y, minDistance, maxPeaks)
    kept = [];
    for k = 1:numel(peaks)
        if isempty(kept) || all(abs(peaks(k) - kept) >= minDistance)
            kept(end + 1) = peaks(k); %#ok<AGROW>
        end
        if numel(kept) >= maxPeaks
            break;
        end
    end
    if isempty(kept)
        [~, kept] = max(y);
    end
end

function width = fwhmAtPeak(y, peak)
    halfHeight = y(peak) / 2;
    left = peak;
    while left > 1 && y(left) > halfHeight
        left = left - 1;
    end
    right = peak;
    while right < numel(y) && y(right) > halfHeight
        right = right + 1;
    end
    width = right - left + 1;
end

function ratio = estimateTailRatio(sig)
    threshold = quantileLocal(sig(:), 0.995);
    mask = sig >= threshold;
    expanded = conv2(double(mask), ones(9, 21), 'same') > 0;
    totalEnergy = sum(sig(:).^2) + eps;
    tailEnergy = sum(sig(~expanded).^2);
    ratio = tailEnergy / totalEnergy;
end

function peakiness = robustPeakiness(y)
    y = double(y(:));
    rawPeakiness = (max(y) - median(y)) / (madLike(y) + eps);
    peakiness = min(50, rawPeakiness);
end

function value = madLike(y)
    med = median(y);
    value = median(abs(y - med)) / 0.6745 + eps;
end

function value = safeRatio(a, b)
    if ~isfinite(a) || ~isfinite(b) || b <= 0
        value = 0;
    else
        value = a / b;
    end
end

function q = quantileLocal(values, p)
    values = sort(values(:));
    if isempty(values)
        q = 0;
        return;
    end
    idx = min(numel(values), max(1, round(p * numel(values))));
    q = values(idx);
end
