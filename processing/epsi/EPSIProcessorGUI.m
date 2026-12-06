function EPSIProcessorGUI(varargin)
%EPSIPROCESSORGUI Interactive EPSI viewer and Varian fid exporter.
%   Drag/drop is enabled by default. EPSIProcessorGUI('EnableDragDrop', false)
%   skips the third-party CEF extension when diagnosing native crashes.

    options = inputParser;
    options.addParameter('EnableDragDrop', true, ...
        @(value) islogical(value) && isscalar(value));
    options.parse(varargin{:});
    enableDragDrop = options.Results.EnableDragDrop;
    startupLog('Starting; EnableDragDrop=%d; MATLAB=%s', enableDragDrop, version);
    if enableDragDrop && ~isMATLABReleaseOlderThan('R2025a')
        try
            if ~isprop(groot, 'ForceIndependentlyHostedFigures')
                addprop(groot, 'ForceIndependentlyHostedFigures');
            end
        catch ME
            startupLog('Independent figure hosting unavailable: %s', ME.message);
        end
    end

    app = struct();
    app.projectRoot = fileparts(fileparts(mfilename('fullpath')));
    app.result = [];
    app.processingParams = defaultEPSIParams();
    app.nblocks = 1;
    app.currentBlock = 1;
    app.projectionFigure = [];
    app.dragDropEnabled = false;

    fig = uifigure('Name', 'EPSI Processor', 'Position', [100 80 1180 740]);
    setappdata(fig, 'EPSIDragDropRequested', enableDragDrop);
    fig.CloseRequestFcn = @closeMainWindow;
    startupLog('Main figure created');

    grid = uigridlayout(fig, [1 2]);
    grid.ColumnWidth = {330, '1x'};
    grid.RowHeight = {'1x'};

    panel = uipanel(grid, 'Title', 'Input and Parameters');
    panel.Layout.Row = 1;
    panel.Layout.Column = 1;
    controls = uigridlayout(panel, [21 3]);
    controls.Tag = 'EPSIControlsGrid';
    controls.Scrollable = 'on';
    controls.RowHeight = [repmat({28}, 1, 20), {96}];
    controls.ColumnWidth = {86, '1x', 72};
    controls.Padding = [10 8 10 8];

    inputEdit = labeledEdit(controls, 1, 'Input fid', '');
    inputBrowse = uibutton(controls, 'Text', 'Browse', 'ButtonPushedFcn', @browseInput);
    inputBrowse.Layout.Row = 1;
    inputBrowse.Layout.Column = 3;

    outputEdit = labeledEdit(controls, 2, 'Output dir', '');
    outputBrowse = uibutton(controls, 'Text', 'Browse', 'ButtonPushedFcn', @browseOutput);
    outputBrowse.Layout.Row = 2;
    outputBrowse.Layout.Column = 3;

    np1Edit = labeledNumeric(controls, 3, 'np1 total', 150, 1, Inf, 1);
    np2Edit = labeledNumeric(controls, 4, 'np2', 256, 1, Inf, 1);
    stepEdit = labeledNumeric(controls, 5, 'step', 151, 1, Inf, 1);
    fn2Edit = labeledNumeric(controls, 6, 'fn2', 1024, 1, Inf, 1);
    fn2Edit.Tag = 'fn2';
    fn2Edit.ValueChangedFcn = @fn2Changed;
    taEdit = labeledNumeric(controls, 7, 'Ta (us)', 400, eps, Inf, 0);
    correctionLabel = uilabel(controls, 'Text', 'Correction');
    correctionLabel.Layout.Row = 8;
    correctionLabel.Layout.Column = 1;
    autoShearCheck = uicheckbox(controls, 'Text', 'Auto shear and F1 align', 'Value', true);
    autoShearCheck.Tooltip = 'Apply only corrections that improve row consistency or +Ga/-Ga F1 alignment.';
    autoShearCheck.Layout.Row = 8;
    autoShearCheck.Layout.Column = [2 3];
    spectrumLabel = uilabel(controls, 'Text', 'Spectrum');
    spectrumLabel.Layout.Row = 9;
    spectrumLabel.Layout.Column = 1;
    spectrumDrop = uidropdown(controls, ...
        'Items', {'Magnitude', 'Phase-sensitive'}, ...
        'Value', 'Magnitude', ...
        'ValueChangedFcn', @phaseSettingsChanged);
    spectrumDrop.Tag = 'SpectrumModeDropDown';
    spectrumDrop.Tooltip = 'Magnitude uses abs(S). Phase-sensitive preserves the complex spectrum and displays its phased real part.';
    spectrumDrop.Layout.Row = 9;
    spectrumDrop.Layout.Column = [2 3];

    autoPhaseLabel = uilabel(controls, 'Text', 'Phase');
    autoPhaseLabel.Layout.Row = 10;
    autoPhaseLabel.Layout.Column = 1;
    autoPhaseCheck = uicheckbox(controls, 'Text', 'Auto phase', 'Value', true, ...
        'ValueChangedFcn', @phaseSettingsChanged);
    autoPhaseCheck.Tooltip = 'Fit a zero-order plus linear F1/F2 phase plane from strong complex-spectrum points.';
    autoPhaseCheck.Layout.Row = 10;
    autoPhaseCheck.Layout.Column = [2 3];

    [phase0Label, phase0Slider] = phaseSlider(controls, 11, 'P0', [-180 180], 0, 'phase0');
    phase0Slider.Tooltip = 'Manual zero-order phase added after automatic phasing.';
    [phase1F1Label, phase1F1Slider] = phaseSlider(controls, 12, 'F1 P1', [-1440 1440], 0, 'phase1f1');
    phase1F1Slider.Tooltip = 'Manual edge-to-edge linear phase along F1.';
    [phase1F2Label, phase1F2Slider] = phaseSlider(controls, 13, 'F2 P1', [-1440 1440], 0, 'phase1f2');
    phase1F2Slider.Tooltip = 'Manual edge-to-edge linear phase along F2.';
    phaseSliders = [phase0Slider, phase1F1Slider, phase1F2Slider];
    for phaseIndex = 1:numel(phaseSliders)
        phaseSliders(phaseIndex).ValueChangingFcn = @phaseSliderChanging;
        phaseSliders(phaseIndex).ValueChangedFcn = @phaseSliderChanged;
    end

    levelLabel = uilabel(controls, 'Text', 'Levels');
    levelLabel.Layout.Row = 14;
    levelLabel.Layout.Column = 1;
    levelEdit = uispinner(controls, 'Value', 12, 'Limits', [1 Inf], 'Step', 1, 'RoundFractionalValues', 'on');
    levelEdit.Layout.Row = 14;
    levelEdit.Layout.Column = [2 3];
    levelEdit.ValueChangedFcn = @refreshPlot;
    levelEdit.ValueChangingFcn = @levelChanging;

    dataLabel = uilabel(controls, 'Text', 'Data');
    dataLabel.Layout.Row = 15;
    dataLabel.Layout.Column = 1;
    dataDrop = uidropdown(controls, 'Items', {'+Ga', '-Ga', '+Ga + -Ga'}, 'Value', '-Ga', 'ValueChangedFcn', @refreshPlot);
    dataDrop.Layout.Row = 15;
    dataDrop.Layout.Column = [2 3];

    plotLabel = uilabel(controls, 'Text', 'Plot');
    plotLabel.Layout.Row = 16;
    plotLabel.Layout.Column = 1;
    plotDrop = uidropdown(controls, 'Items', {'contour', 'surf'}, 'Value', 'contour', 'ValueChangedFcn', @refreshPlot);
    plotDrop.Layout.Row = 16;
    plotDrop.Layout.Column = [2 3];

    prevButton = uibutton(controls, 'Text', '< Block', 'ButtonPushedFcn', @previousBlock);
    prevButton.Layout.Row = 17;
    prevButton.Layout.Column = 1;
    pageLabel = uilabel(controls, 'Text', 'Block 1 / 1', 'HorizontalAlignment', 'center');
    pageLabel.Layout.Row = 17;
    pageLabel.Layout.Column = 2;
    nextButton = uibutton(controls, 'Text', 'Block >', 'ButtonPushedFcn', @nextBlock);
    nextButton.Layout.Row = 17;
    nextButton.Layout.Column = 3;

    processButton = uibutton(controls, 'Text', 'Process', 'ButtonPushedFcn', @processData);
    processButton.Layout.Row = 18;
    processButton.Layout.Column = 1;

    exportProjectionButton = uibutton(controls, 'Text', 'Advanced processing', ...
        'ButtonPushedFcn', @openProjectionWindow);
    exportProjectionButton.Tooltip = ['Open +/-Ga optimization, 2D window/export, ' ...
        'spatial projection, phase correction, and 1D export.'];
    exportProjectionButton.Layout.Row = 18;
    exportProjectionButton.Layout.Column = [2 3];

    presetButton = uibutton(controls, 'Text', 'Load preset', 'ButtonPushedFcn', @loadPresetData);
    presetButton.Layout.Row = 19;
    presetButton.Layout.Column = [1 3];

    statusArea = uitextarea(controls, 'Editable', 'off');
    statusArea.Layout.Row = 20;
    statusArea.Layout.Column = [1 3];
    statusArea.Value = {'Drop a Varian .fid dataset here, or use Browse.'};

    existingControls = controls.Children;
    for controlIndex = 1:numel(existingControls)
        if existingControls(controlIndex).Layout.Row >= 6
            existingControls(controlIndex).Layout.Row = ...
                existingControls(controlIndex).Layout.Row + 1;
        end
    end
    fn1Edit = labeledNumeric(controls, 6, 'fn1', ...
        app.processingParams.fn1, 1, Inf, 1);
    fn1Edit.Tag = 'fn1';
    fn1Edit.ValueChangedFcn = @fn1Changed;

    plotPanel = uipanel(grid, 'Title', 'Preview');
    plotPanel.Layout.Row = 1;
    plotPanel.Layout.Column = 2;
    plotGrid = uigridlayout(plotPanel, [2 1]);
    plotGrid.RowHeight = {'1x', 150};
    ax2D = uiaxes(plotGrid);
    ax2D.Layout.Row = 1;
    axProjection = uiaxes(plotGrid);
    axProjection.Layout.Row = 2;
    updatePageLabel();
    startupLog('Controls and axes created');
    installDragDrop();
    drawnow;
    startupLog('Initialization completed');

    function browseInput(~, ~)
        startupLog('Input Browse opened');
        selected = uigetdir(app.projectRoot, 'Select input .fid folder');
        startupLog('Input Browse returned');
        restoreMainWindow();
        if isequal(selected, 0)
            return;
        end
        try
            setInputFolder(normalizeEPSIInputPath(selected), 'Selected');
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function browseOutput(~, ~)
        startupLog('Output Browse opened');
        startDir = outputEdit.Value;
        if isempty(startDir) || ~exist(startDir, 'dir')
            startDir = app.projectRoot;
        end
        selected = uigetdir(startDir, 'Select output folder');
        startupLog('Output Browse returned');
        restoreMainWindow();
        if isequal(selected, 0)
            return;
        end
        outputEdit.Value = selected;
    end

    function succeeded = processData(~, ~)
        succeeded = false;
        try
            params = readParams();
            inputFolder = char(inputEdit.Value);
            if isempty(inputFolder) || ~exist(inputFolder, 'dir')
                error('Please select a valid input .fid folder.');
            end
            if isempty(outputEdit.Value)
                outputEdit.Value = defaultOutputDir(inputFolder);
            end
            app.result = processEPSIData(inputFolder, params);
            app.processingParams = app.result.params;
            app.nblocks = app.result.nblocks;
            score = scoreEPSIResult(app.result);
            statusArea.Value = {
                sprintf('Input: %s', inputFolder)
                sprintf('Block %d / %d, swF2 %.6g Hz, actual samples %.4g', ...
                    app.result.params.block, app.nblocks, app.result.swF2, app.result.actualSamplingPointsF1)
                sprintf('fn1=%d, FID shift=%d points (%.4g us), effective Ta=%.4g us', ...
                    app.result.params.fn1, app.result.receiverDelayPoints, ...
                    app.result.receiverDelayPoints * app.result.dwellTime * 1e6, ...
                    app.result.effectiveTa * 1e6)
                sprintf('shear +Ga=%.4g, -Ga=%.4g point/row; F1 alignment %.3f -> %.3f', ...
                    app.result.plusShearSlope, app.result.minusShearSlope, ...
                    app.result.alignmentBefore, app.result.alignmentAfter)
                sprintf('Sig size: %d x %d', size(app.result.SigMinus, 1), size(app.result.SigMinus, 2))
                sprintf('Score %.4g, tail %.4g, +Ga tail %.4g, -Ga tail %.4g', ...
                    score.total, score.tailRatio, score.plusTailRatio, score.minusTailRatio)
                sprintf('F1 FWHM %.4g, F2 FWHM %.4g', score.f1Fwhm, score.f2Fwhm)
                sprintf('F1 peaks %d sep %.4g, F2 peaks %d sep %.4g', ...
                    score.f1PeakCount, score.f1Separation, score.f2PeakCount, score.f2Separation)
            };
            if strcmp(spectrumDrop.Value, 'Phase-sensitive')
                phaseValues = app.result.phaseInfoSum.totalDegrees;
                statusArea.Value = [statusArea.Value; {
                    sprintf('Phase-sensitive sum: P0=%.3g deg, F1 P1=%.3g deg, F2 P1=%.3g deg', ...
                        phaseValues(1), phaseValues(2), phaseValues(3))
                    sprintf('Strong-point imaginary energy fraction: %.4g', ...
                        app.result.phaseInfoSum.imaginaryFraction)
                }];
            end
            updatePageLabel();
            refreshPlot();
            succeeded = true;
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function fn1Changed(~, ~)
        previousValue = app.processingParams.fn1;
        try
            if isempty(app.result)
                app.processingParams.fn1 = round(fn1Edit.Value);
                return;
            end
            if ~isempty(app.projectionFigure) && isvalid(app.projectionFigure) ...
                    && isappdata(app.projectionFigure, 'EPSISetFn1') ...
                    && strcmp(getappdata(app.projectionFigure, 'EPSIInputFidFolder'), inputEdit.Value) ...
                    && getappdata(app.projectionFigure, 'EPSIBlock') == app.currentBlock
                setFn1 = getappdata(app.projectionFigure, 'EPSISetFn1');
                setFn1(round(fn1Edit.Value));
            elseif ~processData([], [])
                fn1Edit.Value = previousValue;
                app.processingParams.fn1 = previousValue;
            end
        catch ME
            fn1Edit.Value = previousValue;
            app.processingParams.fn1 = previousValue;
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function openProjectionWindow(~, ~)
        try
            if isempty(app.result)
                processData([], []);
            end
            if isempty(app.result)
                error('Process the selected dataset before opening Advanced processing.');
            end
            outputDir = char(outputEdit.Value);
            if isempty(outputDir)
                outputDir = defaultOutputDir(char(inputEdit.Value));
                outputEdit.Value = outputDir;
            end
            if ~isempty(app.projectionFigure) && isvalid(app.projectionFigure)
                delete(app.projectionFigure);
            end
            app.projectionFigure = EPSIProjectionGUI(app.result, outputDir, ...
                char(inputEdit.Value), char(dataDrop.Value), char(spectrumDrop.Value), ...
                @advancedResultChanged);
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function fn2Changed(~, ~)
        previousValue = app.processingParams.fn2;
        try
            if isempty(app.result)
                app.processingParams.fn2 = round(fn2Edit.Value);
                return;
            end
            if ~isempty(app.projectionFigure) && isvalid(app.projectionFigure) ...
                    && isappdata(app.projectionFigure, 'EPSISetFn2') ...
                    && strcmp(getappdata(app.projectionFigure, 'EPSIInputFidFolder'), inputEdit.Value) ...
                    && getappdata(app.projectionFigure, 'EPSIBlock') == app.currentBlock
                setFn2 = getappdata(app.projectionFigure, 'EPSISetFn2');
                setFn2(round(fn2Edit.Value));
            elseif ~processData([], [])
                fn2Edit.Value = previousValue;
                app.processingParams.fn2 = previousValue;
            end
        catch ME
            fn2Edit.Value = previousValue;
            app.processingParams.fn2 = previousValue;
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function loadPresetData(~, ~)
        try
            inputFolder = char(inputEdit.Value);
            if isempty(inputFolder)
                error('Please select an input .fid folder first.');
            end
            [~, inputName, inputExt] = fileparts(inputFolder);
            inputKey = [inputName inputExt];
            presets = loadEPSIPresets20260725();
            presetNames = {presets.inputName};
            idx = find(strcmpi(presetNames, inputKey), 1);
            if isempty(idx)
                idx = findPresetByPartialName(inputKey, presetNames);
            end
            if isempty(idx)
                error(['No preset found for "%s". Open Advanced processing ' ...
                    'and use Optimize +/-Ga to scan this dataset.'], inputKey);
            end
            preset = presets(idx);
            params = readParams();
            params.block = preset.block;
            params.np1 = preset.np1;
            params.np2 = preset.np2;
            params.step = preset.step;
            params.fn1 = preset.fn1;
            params.fn2 = preset.fn2;
            params.plusOffset = preset.plusOffset;
            if isfield(preset, 'minusOffset')
                params.minusOffset = preset.minusOffset;
            else
                params.minusOffset = 0;
            end
            params.sumPlusShift = preset.sumPlusShift;
            applyParams(params);
            statusArea.Value = {
                sprintf('Loaded preset for: %s', preset.inputName)
                sprintf('score %.4g tail %.4g +Ga tail %.4g', preset.score, preset.tailRatio, preset.plusTailRatio)
                presetQualityLine(preset)
                'Processing with loaded parameters...'
            };
            drawnow;
            processData([], []);
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function refreshPlot(~, ~, levelOverride)
        if isempty(app.result)
            return;
        end
        if nargin < 3 || isempty(levelOverride)
            levelValue = levelEdit.Value;
        else
            levelValue = levelOverride;
        end
        levelValue = max(1, round(levelValue));
        [sig, projection, titleText, ~, ~, isPhaseSensitive] = selectedData();
        cla(ax2D, 'reset');
        cla(axProjection, 'reset');
        switch plotDrop.Value
            case 'contour'
                if isPhaseSensitive
                    contour(ax2D, sig, signedContourLevels(sig, levelValue), ...
                        'LineWidth', 0.8);
                    peakMagnitude = max(abs(sig(:)), [], 'omitnan');
                    if isfinite(peakMagnitude) && peakMagnitude > 0
                        clim(ax2D, [-peakMagnitude, peakMagnitude]);
                    end
                else
                    contour(ax2D, sig, levelValue);
                end
                view(ax2D, 2);
            case 'surf'
                surf(ax2D, sig, 'EdgeColor', 'none');
                if isPhaseSensitive
                    peakMagnitude = max(abs(sig(:)), [], 'omitnan');
                    if isfinite(peakMagnitude) && peakMagnitude > 0
                        clim(ax2D, [-peakMagnitude, peakMagnitude]);
                    end
                end
                view(ax2D, 3);
        end
        colorbar(ax2D);
        axis(ax2D, 'tight');
        ax2D.XLimMode = 'auto';
        ax2D.YLimMode = 'auto';
        ax2D.ZLimMode = 'auto';
        title(ax2D, titleText);
        xlabel(ax2D, 'F2 point');
        ylabel(ax2D, 'F1 point');
        plot(axProjection, projection);
        axis(axProjection, 'tight');
        axProjection.XLimMode = 'auto';
        axProjection.YLimMode = 'auto';
        title(axProjection, [titleText ' F2 projection']);
        xlabel(axProjection, 'F2 point');
        ylabel(axProjection, 'sum intensity');
        drawnow;
    end

    function levelChanging(~, event)
        refreshPlot([], [], event.Value);
    end

    function params = readParams()
        params = app.processingParams;
        params.block = app.currentBlock;
        params.np1 = round(np1Edit.Value);
        params.np2 = round(np2Edit.Value);
        params.step = round(stepEdit.Value);
        params.fn1 = round(fn1Edit.Value);
        params.fn2 = round(fn2Edit.Value);
        params.Ta = taEdit.Value * 1e-6;
        params.sumPhaseCorrect = true;
        params.autoShearAlign = autoShearCheck.Value;
        params.spectrumMode = lower(spectrumDrop.Value);
        params.autoPhase = autoPhaseCheck.Value;
        params.phase0Degrees = phase0Slider.Value;
        params.phase1F1Degrees = phase1F1Slider.Value;
        params.phase1F2Degrees = phase1F2Slider.Value;
    end

    function applyParams(params)
        app.processingParams = params;
        app.currentBlock = min(max(1, round(params.block)), app.nblocks);
        np1Edit.Value = params.np1;
        np2Edit.Value = params.np2;
        stepEdit.Value = params.step;
        fn1Edit.Value = params.fn1;
        fn2Edit.Value = params.fn2;
        taEdit.Value = params.Ta * 1e6;
        if isfield(params, 'autoShearAlign')
            autoShearCheck.Value = params.autoShearAlign;
        end
        if isfield(params, 'spectrumMode') && strcmpi(params.spectrumMode, 'phase-sensitive')
            spectrumDrop.Value = 'Phase-sensitive';
        end
        if isfield(params, 'autoPhase')
            autoPhaseCheck.Value = params.autoPhase;
        end
        if isfield(params, 'phase0Degrees')
            phase0Slider.Value = clampValue(params.phase0Degrees, phase0Slider.Limits);
        end
        if isfield(params, 'phase1F1Degrees')
            phase1F1Slider.Value = clampValue(params.phase1F1Degrees, phase1F1Slider.Limits);
        end
        if isfield(params, 'phase1F2Degrees')
            phase1F2Slider.Value = clampValue(params.phase1F2Degrees, phase1F2Slider.Limits);
        end
        updatePhaseLabels();
        updatePageLabel();
    end

    function advancedResultChanged(updatedResult)
        if ~isvalid(fig)
            return;
        end
        app.processingParams = updatedResult.params;
        fn1Edit.Value = updatedResult.params.fn1;
        fn2Edit.Value = updatedResult.params.fn2;
        if app.currentBlock == updatedResult.params.block
            app.result = updatedResult;
            % Keep the basic window's independent phase/display choices.
            app.result = rephaseEPSIResult(app.result, readParams());
            refreshPlot();
        end
        statusArea.Value = {
            'Advanced processing parameters updated.'
            sprintf('fn1=%d, +Ga offset=%d, -Ga offset=%d, Sum F1 shift=%.4g', ...
                updatedResult.params.fn1, updatedResult.params.plusOffset, ...
                updatedResult.params.minusOffset, updatedResult.params.sumPlusShift)
            sprintf('FID shift=%.4g us, Grad dead=%.4g us', ...
                updatedResult.params.receiverDelay * 1e6, ...
                updatedResult.params.gradientDeadTime * 1e6)
        };
    end

    function idx = findPresetByPartialName(inputKey, presetNames)
        idx = [];
        keyLower = lower(inputKey);
        for ii = 1:numel(presetNames)
            presetLower = lower(presetNames{ii});
            if contains(keyLower, presetLower) || contains(presetLower, keyLower)
                idx = ii;
                return;
            end
        end
    end

    function line = presetQualityLine(preset)
        if isfield(preset, 'f1Fwhm') && ~isempty(preset.f1Fwhm)
            line = sprintf('F1-FWHM %.4g F2-FWHM %.4g peaks %d/%d', ...
                preset.f1Fwhm, preset.f2Fwhm, preset.f1PeakCount, preset.f2PeakCount);
        else
            line = 'Preset quality metrics unavailable.';
        end
    end

    function [sig, projection, titleText, timeData, selectedFn1, isPhaseSensitive] = selectedData()
        isPhaseSensitive = strcmp(spectrumDrop.Value, 'Phase-sensitive');
        switch dataDrop.Value
            case '+Ga'
                titleText = '+Ga';
                if isPhaseSensitive
                    sig = app.result.PhaseSigPlus;
                    projection = app.result.phaseProjectionPlusF2;
                    timeData = app.result.varianPlusPhaseSensitive;
                else
                    sig = app.result.SigPlus;
                    projection = app.result.projectionPlusF2;
                    timeData = app.result.varianPlusOffset;
                end
                selectedFn1 = app.result.params.fn1;
            case '-Ga'
                titleText = '-Ga';
                if isPhaseSensitive
                    sig = app.result.PhaseSigMinus;
                    projection = app.result.phaseProjectionMinusF2;
                    timeData = app.result.varianMinusPhaseSensitive;
                else
                    sig = app.result.SigMinus;
                    projection = app.result.projectionMinusF2;
                    timeData = app.result.varianMinus;
                end
                selectedFn1 = app.result.params.fn1;
            otherwise
                titleText = '+Ga + -Ga';
                if isPhaseSensitive
                    sig = app.result.PhaseSigSum;
                    projection = app.result.phaseProjectionSumF2;
                    timeData = app.result.varianSumPhaseSensitive;
                else
                    sig = app.result.SigSum;
                    projection = app.result.projectionSumF2;
                    timeData = app.result.varianSum;
                end
                selectedFn1 = app.result.fn1Sum;
        end
        if isPhaseSensitive
            titleText = [titleText ' phase-sensitive'];
        end
    end

    function phaseSettingsChanged(~, ~)
        if isempty(app.result)
            return;
        end
        processData([], []);
    end

    function phaseSliderChanging(source, event)
        updateManualPhasePreview(source.Tag, event.Value);
    end

    function phaseSliderChanged(source, event)
        source.Value = event.Value;
        updateManualPhasePreview(source.Tag, event.Value);
    end

    function updateManualPhasePreview(changedTag, changedValue)
        phaseValues = [phase0Slider.Value, phase1F1Slider.Value, phase1F2Slider.Value];
        switch changedTag
            case 'phase0'
                phaseValues(1) = changedValue;
                phase0Label.Text = sprintf('P0 %.0f', changedValue);
            case 'phase1f1'
                phaseValues(2) = changedValue;
                phase1F1Label.Text = sprintf('F1 P1 %.0f', changedValue);
            case 'phase1f2'
                phaseValues(3) = changedValue;
                phase1F2Label.Text = sprintf('F2 P1 %.0f', changedValue);
        end
        if isempty(app.result) || ~strcmp(spectrumDrop.Value, 'Phase-sensitive')
            return;
        end
        params = readParams();
        params.phase0Degrees = phaseValues(1);
        params.phase1F1Degrees = phaseValues(2);
        params.phase1F2Degrees = phaseValues(3);
        app.result = rephaseEPSIResult(app.result, params);
        refreshPlot();
    end

    function updatePhaseLabels()
        phase0Label.Text = sprintf('P0 %.0f', phase0Slider.Value);
        phase1F1Label.Text = sprintf('F1 P1 %.0f', phase1F1Slider.Value);
        phase1F2Label.Text = sprintf('F2 P1 %.0f', phase1F2Slider.Value);
    end

    function outDir = defaultOutputDir(inputFolder)
        [parentDir, inputName] = fileparts(inputFolder);
        if isempty(inputName)
            [parentDir, inputName] = fileparts(parentDir);
        end
        outDir = fullfile(parentDir, 'processed', inputName);
    end

    function detectBlocks(inputFolder)
        try
            inputBase = stripFidSuffix(char(inputFolder));
            [~, ~, ~, nblocks] = load_fid(inputBase, 1, 1);
            app.nblocks = max(1, nblocks);
            app.currentBlock = min(max(1, app.currentBlock), app.nblocks);
            statusArea.Value = {
                sprintf('Input: %s', inputFolder)
                sprintf('Detected %d block(s).', app.nblocks)
            };
        catch ME
            app.nblocks = 1;
            app.currentBlock = 1;
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function installDragDrop()
        if ~enableDragDrop
            statusArea.Value = {'Choose an input .fid folder with Browse.'};
            startupLog('Legacy CEF drag/drop skipped (compatibility mode)');
            return;
        end
        try
            startupLog('Installing legacy CEF drag/drop');
            uiFileDnD(fig, @inputDropped);
            app.dragDropEnabled = true;
            statusArea.Value = {
                'Drop a .fid folder, or its fid/procpar file, anywhere in this window.'
                'Processing parameters are preserved when a new dataset is dropped.'
            };
        catch ME
            startupLog('Legacy CEF drag/drop failed: %s', ME.message);
            app.dragDropEnabled = false;
            statusArea.Value = {
                'Choose an input .fid folder with Browse.'
                sprintf('Drag/drop is unavailable: %s', ME.message)
            };
        end
    end

    function inputDropped(~, eventData)
        try
            inputFolder = normalizeEPSIInputPath(eventData.names);
            setInputFolder(inputFolder, 'Dropped');
            restoreMainWindow();
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function setInputFolder(inputFolder, sourceText)
        inputEdit.Value = inputFolder;
        outputEdit.Value = defaultOutputDir(inputFolder);
        app.result = [];
        if ~isempty(app.projectionFigure) && isvalid(app.projectionFigure)
            delete(app.projectionFigure);
            app.projectionFigure = [];
        end
        cla(ax2D, 'reset');
        cla(axProjection, 'reset');
        detectBlocks(inputFolder);
        statusArea.Value = [
            {sprintf('%s input: %s', sourceText, inputFolder)}
            statusArea.Value(:)
            {'Parameters were preserved. Press Process when ready.'}
        ];
        updatePageLabel();
    end

    function previousBlock(~, ~)
        app.currentBlock = max(1, app.currentBlock - 1);
        updatePageLabel();
        processData([], []);
    end

    function nextBlock(~, ~)
        app.currentBlock = min(app.nblocks, app.currentBlock + 1);
        updatePageLabel();
        processData([], []);
    end

    function updatePageLabel()
        pageLabel.Text = sprintf('Block %d / %d', app.currentBlock, app.nblocks);
        if app.currentBlock > 1
            prevButton.Enable = 'on';
        else
            prevButton.Enable = 'off';
        end
        if app.currentBlock < app.nblocks
            nextButton.Enable = 'on';
        else
            nextButton.Enable = 'off';
        end
    end

    function restoreMainWindow()
        try
            if isprop(fig, 'WindowState')
                fig.WindowState = 'normal';
            end
            fig.Visible = 'on';
            drawnow;
            figure(fig);
        catch
            drawnow;
        end
    end

    function closeMainWindow(source, ~)
        startupLog('Main window closing');
        if ~isempty(app.projectionFigure) && isvalid(app.projectionFigure)
            delete(app.projectionFigure);
        end
        delete(source);
    end
end

function startupLog(message, varargin)
    % Close each entry immediately so native process termination cannot buffer it.
    try
        folder = fullfile(tempdir, 'SCALAR-NMR-EPSI');
        if ~isfolder(folder)
            mkdir(folder);
        end
        file = fopen(fullfile(folder, 'startup.log'), 'a');
        if file < 0
            return;
        end
        cleanup = onCleanup(@() fclose(file));
        fprintf(file, '[%s] %s\n', ...
            char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss.SSS')), ...
            sprintf(message, varargin{:}));
    catch
        % Diagnostics must not prevent startup on a read-only installation.
    end
end

function fidBase = stripFidSuffix(fidFolder)
    fidBase = char(fidFolder);
    if endsWith(fidBase, '.fid', 'IgnoreCase', true)
        fidBase = fidBase(1:end - 4);
    end
end

function edit = labeledEdit(parent, row, labelText, value)
    label = uilabel(parent, 'Text', labelText);
    label.Layout.Row = row;
    label.Layout.Column = 1;
    edit = uieditfield(parent, 'text', 'Value', value);
    edit.Layout.Row = row;
    edit.Layout.Column = 2;
end

function edit = labeledNumeric(parent, row, labelText, value, limitsLow, limitsHigh, roundFractional)
    label = uilabel(parent, 'Text', labelText);
    label.Layout.Row = row;
    label.Layout.Column = 1;
    edit = uieditfield(parent, 'numeric', 'Value', value, 'Limits', [limitsLow limitsHigh]);
    if roundFractional
        edit.RoundFractionalValues = 'on';
    end
    edit.Layout.Row = row;
    edit.Layout.Column = [2 3];
end

function [label, slider] = phaseSlider(parent, row, labelText, limits, value, tag)
    label = uilabel(parent, 'Text', sprintf('%s %.0f', labelText, value));
    label.Layout.Row = row;
    label.Layout.Column = 1;
    slider = uislider(parent, 'Limits', limits, 'Value', value);
    slider.MajorTicks = [];
    slider.MinorTicks = [];
    slider.Tag = tag;
    slider.Layout.Row = row;
    slider.Layout.Column = [2 3];
end

function value = clampValue(value, limits)
    value = min(limits(2), max(limits(1), value));
end

function levels = signedContourLevels(signal, levelCount)
    values = signal(isfinite(signal));
    if isempty(values)
        levels = [-1, 1];
        return;
    end
    peak = max(abs(values));
    if peak <= eps
        levels = [-1, 1];
        return;
    end
    center = median(values);
    noise = 1.4826 * median(abs(values - center));
    firstLevel = max(3 * noise, 0.03 * peak);
    if ~isfinite(firstLevel) || firstLevel >= peak
        firstLevel = 0.2 * peak;
    end
    positiveLevels = linspace(firstLevel, peak, max(1, round(levelCount)));
    levels = [-fliplr(positiveLevels), positiveLevels];
    levels = unique(levels);
end
