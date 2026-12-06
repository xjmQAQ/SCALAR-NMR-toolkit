function report = diagnoseEPSIParams(inputFidFolder, params, options)
%DIAGNOSEEPSIPARAMS Fast no-window EPSI offset/shift diagnostic.
%
% This scan keeps np1/np2/step/fn/Ta fixed and varies +Ga/-Ga offsets and
% the residual +Ga/-Ga sum shift.

    arguments
        inputFidFolder (1,:) char
        params struct
        options.OutputDir (1,:) char = ''
        options.PlusOffsetValues double = []
        options.MinusOffsetValues double = []
        options.SumPlusShiftValues double = []
        options.ProgressFcn = []
    end

    if isempty(options.PlusOffsetValues)
        baseOffset = getFieldOr(params, 'plusOffset', 0);
        options.PlusOffsetValues = unique(round([baseOffset, 16, 18, 20, 0:2:24]), 'stable');
    end
    if isempty(options.SumPlusShiftValues)
        baseShift = getFieldOr(params, 'sumPlusShift', 0);
        options.SumPlusShiftValues = unique([baseShift, 0, -0.25, -0.75, -2.5, -2.75, -4:0.25:4], 'stable');
    end
    if isempty(options.MinusOffsetValues)
        baseOffset = getFieldOr(params, 'minusOffset', 0);
        options.MinusOffsetValues = unique(round([baseOffset, 0:2:24]), 'stable');
    end

    template = makeErrorRow(inputFidFolder, params, MException('EPSI:None', ''));
    rows = repmat(template, 0, 1);
    best = [];
    trial = 0;
    canceled = false;
    candidateCount = numel(options.PlusOffsetValues) * numel(options.MinusOffsetValues) ...
        * numel(options.SumPlusShiftValues);

    for plusOffset = options.PlusOffsetValues(:).'
        if canceled, break; end
        for minusOffset = options.MinusOffsetValues(:).'
            if canceled, break; end
            for sumPlusShift = options.SumPlusShiftValues(:).'
                trial = trial + 1;
                trialParams = params;
                trialParams.plusOffset = max(0, round(plusOffset));
                trialParams.minusOffset = max(0, round(minusOffset));
                trialParams.sumPlusShift = sumPlusShift;
                trialParams.sumPhaseCorrect = true;
                try
                    result = processEPSIData(inputFidFolder, trialParams);
                    score = scoreEPSIResult(result);
                    row = makeRow(inputFidFolder, trialParams, score);
                    rows(end + 1) = row; %#ok<AGROW>
                    if isempty(best) || score.total > best.score.total
                        best = struct('params', trialParams, 'score', score, 'result', result);
                    end
                catch ME
                    rows(end + 1) = makeErrorRow(inputFidFolder, trialParams, ME); %#ok<AGROW>
                end
                if updateProgress(options.ProgressFcn, trial, candidateCount, best)
                    canceled = true;
                    break;
                end
            end
        end
    end

    report = struct();
    report.inputFidFolder = inputFidFolder;
    report.rows = struct2table(rows);
    report.best = best;
    report.trialCount = trial;
    report.candidateCount = candidateCount;
    report.canceled = canceled;

    if ~isempty(options.OutputDir) && ~canceled
        if ~exist(options.OutputDir, 'dir')
            mkdir(options.OutputDir);
        end
        writetable(report.rows, fullfile(options.OutputDir, 'epsi_offset_shift_diagnostic.csv'));
        save(fullfile(options.OutputDir, 'epsi_offset_shift_diagnostic.mat'), 'report');
        report.heatmapPng = fullfile(options.OutputDir, 'epsi_offset_shift_heatmaps.png');
        saveDiagnosticHeatmaps(report.rows, report.heatmapPng);
        save(fullfile(options.OutputDir, 'epsi_offset_shift_diagnostic.mat'), 'report');
    end
end

function cancelRequested = updateProgress(progressFcn, trial, candidateCount, best)
    cancelRequested = false;
    if isempty(progressFcn)
        return;
    end
    try
        callbackResult = progressFcn(trial, candidateCount, best);
        if ~isempty(callbackResult)
            cancelRequested = logical(callbackResult);
        end
    catch
    end
end

function saveDiagnosticHeatmaps(rows, outputPng)
    valid = rows(isfinite(rows.total) & isEmptyError(rows.error), :);
    if isempty(valid)
        return;
    end

    offsets = unique(valid.plusOffset);
    shifts = unique(valid.sumPlusShift);
    totalGrid = metricGrid(valid, offsets, shifts, 'total');
    tailGrid = metricGrid(valid, offsets, shifts, 'tailRatio');
    plusTailGrid = metricGrid(valid, offsets, shifts, 'plusTailRatio');
    f2Grid = metricGrid(valid, offsets, shifts, 'f2Fwhm');

    fig = figure('Visible', 'off', 'Position', [100 100 1100 760]);
    tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    plotHeatmap(offsets, shifts, totalGrid, 'Best score across -Ga offsets');
    plotHeatmap(offsets, shifts, tailGrid, 'Sum tail at best -Ga offset');
    plotHeatmap(offsets, shifts, plusTailGrid, '+Ga tail at best -Ga offset');
    plotHeatmap(offsets, shifts, f2Grid, 'F2 FWHM at best -Ga offset');
    saveas(fig, outputPng);
    close(fig);
end

function grid = metricGrid(rows, offsets, shifts, metricName)
    grid = nan(numel(shifts), numel(offsets));
    for i = 1:numel(shifts)
        for j = 1:numel(offsets)
            hit = rows(rows.plusOffset == offsets(j) & abs(rows.sumPlusShift - shifts(i)) < 1e-12, :);
            if ~isempty(hit)
                [~, bestIndex] = max(hit.total);
                grid(i, j) = hit.(metricName)(bestIndex);
            end
        end
    end
end

function plotHeatmap(offsets, shifts, values, titleText)
    nexttile;
    imagesc(offsets, shifts, values);
    set(gca, 'YDir', 'normal');
    xlabel('+Ga offset');
    ylabel('Sum shift');
    title(titleText);
    colorbar;
end

function mask = isEmptyError(errorValues)
    if isstring(errorValues)
        mask = errorValues == "";
    elseif iscell(errorValues)
        mask = cellfun(@isempty, errorValues);
    else
        mask = arrayfun(@(x) strlength(string(x)) == 0, errorValues);
    end
end

function row = makeRow(inputFidFolder, params, score)
    row = struct();
    row.input = string(inputFidFolder);
    row.block = params.block;
    row.np1 = params.np1;
    row.actualSamplingPoints = params.np1 / 2;
    row.np2 = params.np2;
    row.step = params.step;
    row.fn1 = params.fn1;
    row.fn2 = params.fn2;
    row.plusOffset = params.plusOffset;
    row.minusOffset = params.minusOffset;
    row.sumPlusShift = params.sumPlusShift;
    row.sumPhaseRadians = scoreValueOrNaN(score, 'sumPhaseRadians');
    row.total = score.total;
    row.f2Fwhm = score.f2Fwhm;
    row.f1Fwhm = score.f1Fwhm;
    row.f2Separation = score.f2Separation;
    row.f1Separation = score.f1Separation;
    row.f2PeakCount = score.f2PeakCount;
    row.f1PeakCount = score.f1PeakCount;
    row.tailRatio = score.tailRatio;
    row.plusTailRatio = score.plusTailRatio;
    row.minusTailRatio = score.minusTailRatio;
    row.snrLike = score.snrLike;
    row.error = "";
end

function row = makeErrorRow(inputFidFolder, params, ME)
    row = struct();
    row.input = string(inputFidFolder);
    row.block = getFieldOr(params, 'block', NaN);
    row.np1 = getFieldOr(params, 'np1', NaN);
    row.actualSamplingPoints = getFieldOr(params, 'np1', NaN) / 2;
    row.np2 = getFieldOr(params, 'np2', NaN);
    row.step = getFieldOr(params, 'step', NaN);
    row.fn1 = getFieldOr(params, 'fn1', NaN);
    row.fn2 = getFieldOr(params, 'fn2', NaN);
    row.plusOffset = getFieldOr(params, 'plusOffset', NaN);
    row.minusOffset = getFieldOr(params, 'minusOffset', NaN);
    row.sumPlusShift = getFieldOr(params, 'sumPlusShift', NaN);
    row.sumPhaseRadians = NaN;
    row.total = -inf;
    row.f2Fwhm = inf;
    row.f1Fwhm = inf;
    row.f2Separation = 0;
    row.f1Separation = 0;
    row.f2PeakCount = 0;
    row.f1PeakCount = 0;
    row.tailRatio = inf;
    row.plusTailRatio = inf;
    row.minusTailRatio = inf;
    row.snrLike = 0;
    row.error = string(ME.message);
end

function value = scoreValueOrNaN(s, name)
    if isfield(s, name)
        value = s.(name);
    else
        value = NaN;
    end
end

function value = getFieldOr(s, name, fallback)
    if isfield(s, name)
        value = s.(name);
    else
        value = fallback;
    end
end
