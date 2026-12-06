function report = optimizeEPSI2DWindow(result, options)
%OPTIMIZEEPSI2DWINDOW Select separable 2D windows using EPSI quality metrics.

    arguments
        result struct
        options.SwF1 (1,1) double {mustBeFinite, mustBePositive} = 8012.82051282
        options.OutputDir (1,:) char = ''
        options.ProgressFcn = []
    end

    required = {'varianPlusOffset', 'varianMinus', 'varianSum', ...
        'params', 'swF2', 'SigPlus', 'SigMinus', 'SigSum'};
    for fieldIndex = 1:numel(required)
        if ~isfield(result, required{fieldIndex})
            error('2D window optimization requires result.%s.', required{fieldIndex});
        end
    end

    f1Candidates = windowCandidates('F1');
    f2Candidates = windowCandidates('F2');
    candidateCount = numel(f1Candidates) * numel(f2Candidates);
    rows = repmat(emptyRow(), candidateCount, 1);
    best = [];
    trial = 0;
    canceled = false;

    for f1Index = 1:numel(f1Candidates)
        for f2Index = 1:numel(f2Candidates)
            trial = trial + 1;
            f1 = f1Candidates(f1Index);
            f2 = f2Candidates(f2Index);
            candidateResult = applyCandidate(result, f1, f2, options.SwF1);
            score = scoreEPSIResult(candidateResult);
            rows(trial) = scoreRow(f1, f2, score);
            if isempty(best) || score.total > best.score.total
                best = struct('f1Window', f1.name, ...
                    'f1Parameter', f1.parameter, ...
                    'f2Window', f2.name, ...
                    'f2Parameter', f2.parameter, ...
                    'score', score);
            end
            if updateProgress(options.ProgressFcn, trial, candidateCount, best)
                canceled = true;
                break;
            end
        end
        if canceled
            break;
        end
    end

    rows = rows(1:trial);
    report = struct('rows', struct2table(rows), 'best', best, ...
        'trialCount', trial, 'candidateCount', candidateCount, ...
        'canceled', canceled);
    if ~isempty(options.OutputDir) && ~canceled
        if exist(options.OutputDir, 'dir') ~= 7
            mkdir(options.OutputDir);
        end
        writetable(report.rows, fullfile(options.OutputDir, ...
            'epsi_2d_window_optimization.csv'));
        save(fullfile(options.OutputDir, ...
            'epsi_2d_window_optimization.mat'), 'report');
    end
end

function candidateResult = applyCandidate(result, f1, f2, swF1)
    windowArgs = {'Fn1', result.params.fn1, 'Fn2', result.params.fn2, ...
        'SwF1', swF1, 'SwF2', result.swF2, ...
        'F1Window', f1.name, 'F1Parameter', f1.parameter, ...
        'F2Window', f2.name, 'F2Parameter', f2.parameter};
    plus = applyEPSI2DWindow(result.varianPlusOffset, windowArgs{:});
    minus = applyEPSI2DWindow(result.varianMinus, windowArgs{:});
    sumResult = applyEPSI2DWindow(result.varianSum, windowArgs{:});
    candidateResult = result;
    candidateResult.SigPlus = abs(plus.complexSpectrum);
    candidateResult.SigMinus = abs(minus.complexSpectrum);
    candidateResult.SigSum = abs(sumResult.complexSpectrum);
end

function candidates = windowCandidates(axisName)
    candidates = struct('name', 'None', 'parameter', 0);
    if strcmp(axisName, 'F1')
        exponentialValues = [5 15 30];
    else
        exponentialValues = [1 2 4];
    end
    candidates = appendCandidates(candidates, 'Exponential', exponentialValues);
    candidates = appendCandidates(candidates, 'Gaussian', [0.2 0.3 0.45]);
    candidates = appendCandidates(candidates, 'Cosine-bell', [0.5 1 2]);
    candidates = appendCandidates(candidates, 'Sinc', [0.5 0.75 1]);
end

function candidates = appendCandidates(candidates, name, values)
    for index = 1:numel(values)
        candidates(end + 1) = struct('name', name, ...
            'parameter', values(index)); %#ok<AGROW>
    end
end

function row = emptyRow()
    row = struct('f1Window', "", 'f1Parameter', NaN, ...
        'f2Window', "", 'f2Parameter', NaN, 'total', -inf, ...
        'f1Fwhm', inf, 'f2Fwhm', inf, 'f1PeakCount', 0, ...
        'f2PeakCount', 0, 'tailRatio', inf, 'snrLike', 0);
end

function row = scoreRow(f1, f2, score)
    row = emptyRow();
    row.f1Window = string(f1.name);
    row.f1Parameter = f1.parameter;
    row.f2Window = string(f2.name);
    row.f2Parameter = f2.parameter;
    row.total = score.total;
    row.f1Fwhm = score.f1Fwhm;
    row.f2Fwhm = score.f2Fwhm;
    row.f1PeakCount = score.f1PeakCount;
    row.f2PeakCount = score.f2PeakCount;
    row.tailRatio = score.tailRatio;
    row.snrLike = score.snrLike;
end

function cancelRequested = updateProgress(progressFcn, trial, total, best)
    cancelRequested = false;
    if isempty(progressFcn)
        return;
    end
    try
        callbackResult = progressFcn(trial, total, best);
        if ~isempty(callbackResult)
            cancelRequested = logical(callbackResult);
        end
    catch
    end
end
