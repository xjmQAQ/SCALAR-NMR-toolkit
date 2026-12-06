function report = optimizeEPSIParams(inputFidFolder, options)
%OPTIMIZEEPSIPARAMS Scan no-window EPSI parameters and score the results.

    arguments
        inputFidFolder (1,:) char
        options.OutputDir (1,:) char = ''
        options.Blocks double = []
        options.Np1Values double = []
        options.StepValues double = []
        options.PlusOffsetValues double = 0:2:24
        options.MinusOffsetValues double = 0
        options.SumPlusShiftValues double = -6:0.25:6
        options.Fn1Values double = []
        options.Np2 (1,1) double = 256
        options.Fn2 (1,1) double = 1024
        options.Ta (1,1) double = 400e-6
        options.ReceiverDelay (1,1) double = 0
        options.GradientDeadTime (1,1) double = 0
        options.AutoShearAlign (1,1) logical = true
        options.MaxRows (1,1) double = inf
        options.ProgressFcn = []
    end

    baseParams = defaultEPSIParams();
    baseParams.np2 = options.Np2;
    baseParams.fn2 = options.Fn2;
    baseParams.Ta = options.Ta;
    baseParams.receiverDelay = options.ReceiverDelay;
    baseParams.gradientDeadTime = options.GradientDeadTime;
    baseParams.autoShearAlign = options.AutoShearAlign;

    if isempty(options.Np1Values)
        options.Np1Values = unique(round([baseParams.np1, 150, 200]), 'stable');
        options.Np1Values = options.Np1Values(options.Np1Values > 8);
    end
    if isempty(options.StepValues)
        options.StepValues = baseParams.step;
    end
    if isempty(options.Fn1Values)
        options.Fn1Values = epsiFn1Candidates(baseParams.fn1);
    end
    if isempty(options.Blocks)
        options.Blocks = detectBlocks(inputFidFolder);
    end

    templateRow = makeErrorRow(inputFidFolder, baseParams, MException('EPSI:None', ''));
    rowStructs = repmat(templateRow, 0, 1);
    best = [];
    trial = 0;
    stopScan = false;
    canceled = false;
    candidateCount = countOptimizationCandidates(options.Np1Values, options.StepValues, ...
        options.Fn1Values, ...
        options.PlusOffsetValues, options.MinusOffsetValues, ...
        options.SumPlusShiftValues) * numel(options.Blocks);
    rowLimit = options.MaxRows;
    if ~isfinite(rowLimit) || rowLimit <= 0
        rowLimit = candidateCount;
    else
        rowLimit = min(rowLimit, candidateCount);
    end
    for block = options.Blocks(:).'
        if stopScan, break; end
        for np1 = options.Np1Values(:).'
            if stopScan, break; end
            for step = options.StepValues(:).'
                if stopScan, break; end
                for fn1 = options.Fn1Values(:).'
                    if stopScan, break; end
                    for plusOffset = options.PlusOffsetValues(:).'
                        if stopScan, break; end
                        for minusOffset = options.MinusOffsetValues(:).'
                            if stopScan, break; end
                            for sumPlusShift = options.SumPlusShiftValues(:).'
                                if stopScan, break; end
                                if trial >= rowLimit
                                    stopScan = true;
                                    break;
                                end
                                trial = trial + 1;
                                params = baseParams;
                                params.block = block;
                                params.np1 = np1;
                                params.step = step;
                                params.fn1 = fn1;
                                params.plusOffset = plusOffset;
                                params.minusOffset = minusOffset;
                                params.sumPlusShift = sumPlusShift;
                                params.sumPhaseCorrect = true;
                                try
                                    result = processEPSIData(inputFidFolder, params);
                                    score = scoreEPSIResult(result);
                                    row = makeRow(inputFidFolder, params, score);
                                    rowStructs(end + 1) = row; %#ok<AGROW>
                                    if isempty(best) || score.total > best.score.total
                                        best = struct('params', params, 'score', score, 'result', result);
                                    end
                                catch ME
                                    row = makeErrorRow(inputFidFolder, params, ME);
                                    rowStructs(end + 1) = row; %#ok<AGROW>
                                end
                                if updateProgress(options.ProgressFcn, trial, rowLimit, best)
                                    canceled = true;
                                    stopScan = true;
                                    break;
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    report = struct();
    report.inputFidFolder = inputFidFolder;
    report.baseParams = baseParams;
    report.rows = struct2table(rowStructs);
    report.best = best;
    report.trialCount = trial;
    report.candidateCount = candidateCount;
    report.fn1Values = options.Fn1Values;
    report.stoppedEarly = stopScan;
    report.canceled = canceled;

    if ~isempty(options.OutputDir) && ~canceled
        if ~exist(options.OutputDir, 'dir')
            mkdir(options.OutputDir);
        end
        writetable(report.rows, fullfile(options.OutputDir, 'epsi_optimization_scores.csv'));
        save(fullfile(options.OutputDir, 'epsi_optimization_report.mat'), 'report');
        if ~isempty(best)
            savePreview(best.result, fullfile(options.OutputDir, 'best_sum_preview.png'), '+Ga + -Ga best');
        end
        writeOptimizationSummary(report, fullfile(options.OutputDir, 'EPSI_OPTIMIZATION_SUMMARY.md'));
    end
end

function cancelRequested = updateProgress(progressFcn, trial, rowLimit, best)
    cancelRequested = false;
    if isempty(progressFcn)
        return;
    end
    try
        callbackResult = progressFcn(trial, rowLimit, best);
        if ~isempty(callbackResult)
            cancelRequested = logical(callbackResult);
        end
    catch
    end
end

function row = makeRow(inputFidFolder, params, score)
    row = struct();
    row.input = string(inputFidFolder);
    row.block = params.block;
    row.np1 = params.np1;
    row.actualSamplingPoints = params.np1 / 2;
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

function writeOptimizationSummary(report, outputPath)
    rows = report.rows;
    valid = rows(isfinite(rows.total) & isEmptyError(rows.error), :);
    fid = fopen(outputPath, 'w');
    if fid < 0
        error('Cannot write optimization summary: %s', outputPath);
    end
    cleanup = onCleanup(@() fclose(fid));

    fprintf(fid, '# EPSI MATLAB Optimization Summary\n\n');
    fprintf(fid, 'No apodization/windowing was applied.\n\n');
    fprintf(fid, 'Input: `%s`\n\n', report.inputFidFolder);
    fprintf(fid, 'Scanned %d/%d candidates. Stopped early: `%d`.\n\n', ...
        report.trialCount, report.candidateCount, report.stoppedEarly);
    fprintf(fid, '| Score | Tail | +Ga tail | -Ga tail | F1 FWHM | F2 FWHM | F1 peaks | F2 peaks | np1 total | actual pts | fn1 | step | +Ga offset | -Ga offset | Sum shift |\n');
    fprintf(fid, '|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|\n');
    if isempty(valid)
        return;
    end
    valid = sortrows(valid, 'total', 'descend');
    maxRows = min(20, height(valid));
    for k = 1:maxRows
        fprintf(fid, '| %.4g | %.4g | %.4g | %.4g | %.4g | %.4g | %d | %d | %d | %.4g | %d | %d | %d | %d | %.4g |\n', ...
            valid.total(k), valid.tailRatio(k), valid.plusTailRatio(k), valid.minusTailRatio(k), ...
            valid.f1Fwhm(k), valid.f2Fwhm(k), valid.f1PeakCount(k), valid.f2PeakCount(k), ...
            valid.np1(k), valid.actualSamplingPoints(k), valid.fn1(k), valid.step(k), ...
            valid.plusOffset(k), valid.minusOffset(k), valid.sumPlusShift(k));
    end
end

function count = countOptimizationCandidates(np1Values, stepValues, fn1Values, plusOffsetValues, minusOffsetValues, sumPlusShiftValues)
    count = numel(np1Values) * numel(stepValues) * numel(fn1Values) ...
        * numel(plusOffsetValues) * numel(minusOffsetValues) * numel(sumPlusShiftValues);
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

function nblocks = detectBlocks(inputFidFolder)
    fidBase = stripFidSuffix(inputFidFolder);
    [~, ~, ~, nblocks] = load_fid(fidBase, 1, 1);
    nblocks = 1:nblocks;
end

function fidBase = stripFidSuffix(fidFolder)
    fidBase = char(fidFolder);
    if endsWith(fidBase, '.fid', 'IgnoreCase', true)
        fidBase = fidBase(1:end - 4);
    end
end

function savePreview(result, outputPng, titleText)
    fig = figure('Visible', 'off', 'Position', [100 100 1100 800]);
    tiledlayout(fig, 2, 1, 'TileSpacing', 'compact');
    nexttile;
    surf(result.SigSum, 'EdgeColor', 'none');
    title(titleText);
    xlabel('F2 point');
    ylabel('F1 point');
    colorbar;
    view(45, 35);
    nexttile;
    plot(result.projectionSumF2);
    title('F2 projection');
    xlabel('F2 point');
    ylabel('sum intensity');
    saveas(fig, outputPng);
    close(fig);
end
