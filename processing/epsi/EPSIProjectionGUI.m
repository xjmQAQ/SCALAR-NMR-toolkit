function projectionFigure = EPSIProjectionGUI(result, outputDir, inputFidFolder, initialData, initialSpectrum, resultChangedFcn)
%EPSIPROJECTIONGUI Select spatial layers, phase, window, project, and export.

    if nargin < 4 || isempty(initialData)
        initialData = '-Ga';
    end
    if nargin < 5 || isempty(initialSpectrum)
        initialSpectrum = 'Magnitude';
    end
    if nargin < 6
        resultChangedFcn = [];
    end
    requiredFields = {'SigPlus', 'SigMinus', 'SigSum', 'params', 'swF2'};
    for fieldIndex = 1:numel(requiredFields)
        if ~isfield(result, requiredFields{fieldIndex})
            error('Processing result is missing field: %s', requiredFields{fieldIndex});
        end
    end

    projectRoot = fileparts(fileparts(mfilename('fullpath')));
    nF1 = size(result.SigMinus, 1);
    state = struct();
    state.result = result;
    state.phaseReference = result;
    state.spatialDefaults = struct('Tukey', 0.5, 'Gaussian', 0.25);
    state.f2Defaults = struct('Exponential', 2, 'Gaussian', 0.25, ...
        'CosineBell', 1, 'Sinc', 1);
    state.window2DDefaults = struct('Exponential', 2, 'Gaussian', 0.25, ...
        'CosineBell', 1, 'Sinc', 1);
    state.draggingBoundary = '';
    state.firstBoundary = [];
    state.lastBoundary = [];
    state.cachedSpectrum = [];
    state.cachedDisplayName = '';
    state.cachedIsPhaseSensitive = false;
    state.profileWeightLine = [];
    state.projectionRawLine = [];
    state.projectionFinalLine = [];
    state.profileScale = 1;
    state.lastDragLayer = NaN;
    state.dragTimer = [];

    autoPhaseValue = logical(resultParameter(result, 'autoPhase', true));
    phase0Value = resultParameter(result, 'phase0Degrees', 0);
    phase1F1Value = resultParameter(result, 'phase1F1Degrees', 0);
    phase1F2Value = resultParameter(result, 'phase1F2Degrees', 0);

    projectionFigure = uifigure('Name', 'EPSI Advanced Processing', ...
        'Position', [110 70 1320 820]);
    rootGrid = uigridlayout(projectionFigure, [1 2]);
    rootGrid.ColumnWidth = {350, '1x'};
    rootGrid.RowHeight = {'1x'};

    controlPanel = uipanel(rootGrid, 'Title', 'Advanced Processing');
    controlPanel.Layout.Row = 1;
    controlPanel.Layout.Column = 1;
    controlLayout = uigridlayout(controlPanel, [2 1]);
    controlLayout.RowHeight = {'1x', 314};
    controlLayout.Padding = [0 0 0 0];
    controls = uigridlayout(controlLayout, [28 3]);
    controls.Layout.Row = 1;
    controls.ColumnWidth = {105, '1x', 72};
    controls.RowHeight = repmat({28}, 1, 28);
    controls.RowSpacing = 4;
    controls.Padding = [10 8 10 8];
    controls.Scrollable = 'on';

    dataDrop = labeledDropDown(controls, 1, 'Data', ...
        {'+Ga', '-Ga', '+Ga + -Ga'}, initialData, @refreshPreview);
    spectrumDrop = labeledDropDown(controls, 2, 'Spectrum', ...
        {'Magnitude', 'Phase-sensitive'}, initialSpectrum, @spectrumChanged);
    plotDrop = labeledDropDown(controls, 3, 'Map plot', ...
        {'Contour', 'Image'}, 'Contour', @mapPlotChanged);
    levelsEdit = labeledSpinner(controls, 4, 'Levels', 12, [1 100], 1, @refreshPreview);

    autoPhaseCheck = uicheckbox(controls, 'Text', 'Auto phase', ...
        'Value', autoPhaseValue, 'ValueChangedFcn', @phaseSettingsChanged);
    autoPhaseCheck.Layout.Row = 5;
    autoPhaseCheck.Layout.Column = [2 3];
    autoPhaseLabel = uilabel(controls, 'Text', 'Phase');
    autoPhaseLabel.Layout.Row = 5;
    autoPhaseLabel.Layout.Column = 1;

    [phase0Label, phase0Slider] = phaseSlider(controls, 6, 'P0', ...
        [-180 180], phase0Value, 'phase0');
    [phase1F1Label, phase1F1Slider] = phaseSlider(controls, 7, 'F1 P1', ...
        [-1440 1440], phase1F1Value, 'phase1f1');
    [phase1F2Label, phase1F2Slider] = phaseSlider(controls, 8, 'F2 P1', ...
        [-1440 1440], phase1F2Value, 'phase1f2');
    phase0Slider.ValueChangingFcn = @phaseSliderChanging;
    phase0Slider.ValueChangedFcn = @phaseSliderChanged;
    phase1F1Slider.ValueChangingFcn = @phaseSliderChanging;
    phase1F1Slider.ValueChangedFcn = @phaseSliderChanged;
    phase1F2Slider.ValueChangingFcn = @phaseSliderChanging;
    phase1F2Slider.ValueChangedFcn = @phaseSliderChanged;

    windowItems = {'None', 'Exponential', 'Gaussian', 'Cosine-bell', 'Sinc'};
    f1Window2DDrop = labeledDropDown(controls, 9, '2D F1 window', ...
        windowItems, 'None', @f1Window2DChanged);
    f1Parameter2DLabel = uilabel(controls, 'Text', 'F1 parameter');
    f1Parameter2DLabel.Layout.Row = 10;
    f1Parameter2DLabel.Layout.Column = 1;
    f1Parameter2DEdit = uispinner(controls, 'Value', 0, ...
        'Limits', [0 Inf], 'Step', 0.1, 'ValueChangedFcn', @refreshPreview);
    f1Parameter2DEdit.Layout.Row = 10;
    f1Parameter2DEdit.Layout.Column = [2 3];

    f2Window2DDrop = labeledDropDown(controls, 11, '2D F2 window', ...
        windowItems, 'None', @f2Window2DChanged);
    f2Parameter2DLabel = uilabel(controls, 'Text', 'F2 parameter');
    f2Parameter2DLabel.Layout.Row = 12;
    f2Parameter2DLabel.Layout.Column = 1;
    f2Parameter2DEdit = uispinner(controls, 'Value', 0, ...
        'Limits', [0 Inf], 'Step', 0.1, 'ValueChangedFcn', @refreshPreview);
    f2Parameter2DEdit.Layout.Row = 12;
    f2Parameter2DEdit.Layout.Column = [2 3];

    projectionDrop = labeledDropDown(controls, 13, 'Projection', ...
        {'Sum', 'Mean'}, 'Sum', @refreshPreview);
    firstLayerEdit = labeledSpinner(controls, 14, 'First layer', ...
        1, [1 nF1], 1, @layerChanged);
    lastLayerEdit = labeledSpinner(controls, 15, 'Last layer', ...
        nF1, [1 nF1], 1, @layerChanged);

    spatialWindowDrop = labeledDropDown(controls, 16, 'Spatial window', ...
        {'Uniform', 'Hann', 'Hamming', 'Tukey', 'Gaussian'}, ...
        'Uniform', @spatialWindowChanged);
    spatialParameterLabel = uilabel(controls, 'Text', 'Parameter');
    spatialParameterLabel.Layout.Row = 17;
    spatialParameterLabel.Layout.Column = 1;
    spatialParameterEdit = uispinner(controls, 'Value', 0.5, ...
        'Limits', [0 1], 'Step', 0.05, 'ValueChangedFcn', @refreshPreview);
    spatialParameterEdit.Layout.Row = 17;
    spatialParameterEdit.Layout.Column = [2 3];

    normalizeLabel = uilabel(controls, 'Text', 'Weight scale');
    normalizeLabel.Layout.Row = 18;
    normalizeLabel.Layout.Column = 1;
    normalizeCheck = uicheckbox(controls, 'Text', 'Preserve mean weight', ...
        'Value', true, 'ValueChangedFcn', @refreshPreview);
    normalizeCheck.Tooltip = 'Scale spatial weights so their mean remains one.';
    normalizeCheck.Layout.Row = 18;
    normalizeCheck.Layout.Column = [2 3];

    f2WindowDrop = labeledDropDown(controls, 19, 'Projection F2', ...
        {'None', 'Exponential', 'Gaussian', 'Cosine-bell', 'Sinc'}, ...
        'None', @f2WindowChanged);
    f2ParameterLabel = uilabel(controls, 'Text', 'Parameter');
    f2ParameterLabel.Layout.Row = 20;
    f2ParameterLabel.Layout.Column = 1;
    f2ParameterEdit = uispinner(controls, 'Value', 0, ...
        'Limits', [0 Inf], 'Step', 0.1, 'ValueChangedFcn', @refreshPreview);
    f2ParameterEdit.Layout.Row = 20;
    f2ParameterEdit.Layout.Column = [2 3];

    outputLabel = uilabel(controls, 'Text', 'Output dir');
    outputLabel.Layout.Row = 21;
    outputLabel.Layout.Column = 1;
    outputEdit = uieditfield(controls, 'text', 'Value', char(outputDir));
    outputEdit.Layout.Row = 21;
    outputEdit.Layout.Column = 2;
    outputBrowse = uibutton(controls, 'Text', 'Browse', 'ButtonPushedFcn', @browseOutput);
    outputBrowse.Layout.Row = 21;
    outputBrowse.Layout.Column = 3;

    diagnoseButton = uibutton(controls, 'Text', 'Diagnose +/-Ga', ...
        'ButtonPushedFcn', @diagnoseGaData);
    diagnoseButton.Layout.Row = 22;
    diagnoseButton.Layout.Column = [1 3];

    optimizeButton = uibutton(controls, 'Text', 'Optimize +/-Ga', ...
        'ButtonPushedFcn', @optimizeGaData);
    optimizeButton.Layout.Row = 23;
    optimizeButton.Layout.Column = [1 3];

    optimize2DButton = uibutton(controls, 'Text', 'Optimize 2D window', ...
        'ButtonPushedFcn', @optimize2DWindow);
    optimize2DButton.Tooltip = ['Scan F1/F2 None, Exponential, Gaussian, ' ...
        'Cosine-bell, and Sinc windows using the 2D EPSI quality score.'];
    optimize2DButton.Layout.Row = 24;
    optimize2DButton.Layout.Column = [1 3];

    export2DButton = uibutton(controls, 'Text', 'Export windowed 2D fid', ...
        'ButtonPushedFcn', @export2DData);
    export2DButton.Layout.Row = 25;
    export2DButton.Layout.Column = [1 3];

    exportSVGButton = uibutton(controls, 'Text', 'Export 2D SVG', ...
        'ButtonPushedFcn', @export2DSVG);
    exportSVGButton.Tag = 'Export2DSVG';
    exportSVGButton.Tooltip = 'Export the current 2D plot, axes, layer lines, and colorbar.';

    allLayersButton = uibutton(controls, 'Text', 'All layers', ...
        'ButtonPushedFcn', @selectAllLayers);
    allLayersButton.Layout.Row = 26;
    allLayersButton.Layout.Column = [1 3];

    exportButton = uibutton(controls, 'Text', 'Export windowed 1D fid', ...
        'ButtonPushedFcn', @exportProjection);
    exportButton.Layout.Row = 27;
    exportButton.Layout.Column = [1 3];

    closeButton = uibutton(controls, 'Text', 'Close', ...
        'ButtonPushedFcn', @(~, ~) delete(projectionFigure));
    closeButton.Layout.Row = 28;
    closeButton.Layout.Column = [1 3];

    statusArea = uitextarea(controls, 'Editable', 'off');
    statusArea.Layout.Row = 29;
    statusArea.Layout.Column = [1 3];

    % Actions stay reachable while the parameter list scrolls.
    actions = uigridlayout(controlLayout, [7 2]);
    actions.Layout.Row = 2;
    actions.ColumnWidth = {'1x', '1x'};
    actions.RowHeight = {28, 28, 28, 28, 28, 28, '1x'};
    actions.RowSpacing = 4;
    actions.Padding = [10 4 10 8];
    actionButtons = {diagnoseButton, optimizeButton, optimize2DButton, ...
        allLayersButton, export2DButton, exportSVGButton, exportButton, closeButton};
    actionRows = [1 1 2 2 3 4 5 6];
    for actionIndex = 1:numel(actionButtons)
        actionButtons{actionIndex}.Parent = actions;
        actionButtons{actionIndex}.Layout.Row = actionRows(actionIndex);
        if actionIndex <= 4
            actionButtons{actionIndex}.Layout.Column = 1 + mod(actionIndex - 1, 2);
        else
            actionButtons{actionIndex}.Layout.Column = [1 2];
        end
    end
    statusArea.Parent = actions;
    statusArea.Layout.Row = 7;
    statusArea.Layout.Column = [1 2];

    % Keep processing parameters together above phase/window controls.
    existingControls = controls.Children;
    for controlIndex = 1:numel(existingControls)
        existingControls(controlIndex).Layout.Row = ...
            existingControls(controlIndex).Layout.Row + 7;
    end
    controls.RowHeight = repmat({28}, 1, 28);
    actions.ColumnWidth = {'1x', '1x'};
    actions.RowHeight = {28, 28, 28, 28, 28, 28, '1x'};
    fn1Edit = labeledSpinner(controls, 1, 'fn1', ...
        resultParameter(result, 'fn1', nF1), [1 Inf], 5, @processingSettingsChanged);
    fn1Edit.Tag = 'fn1';
    fn2Edit = labeledSpinner(controls, 2, 'fn2', ...
        resultParameter(result, 'fn2', size(result.SigMinus, 2)), ...
        [1 Inf], 128, @processingSettingsChanged);
    fn2Edit.Tag = 'fn2';
    receiverDelayEdit = labeledSpinner(controls, 3, 'FID shift (us)', ...
        resultParameter(result, 'receiverDelay', 0) * 1e6, ...
        [-Inf Inf], 1, @processingSettingsChanged, false);
    receiverDelayEdit.Tag = 'receiverDelay';
    receiverDelayEdit.RoundFractionalValues = 'off';
    receiverDelayEdit.Tooltip = 'Positive values left-shift the raw complex FID; negative values right-shift it.';
    gradientDeadEdit = labeledSpinner(controls, 4, 'Grad dead (us)', ...
        resultParameter(result, 'gradientDeadTime', 0) * 1e6, ...
        [0 Inf], 1, @processingSettingsChanged, false);
    gradientDeadEdit.Tag = 'gradientDeadTime';
    gradientDeadEdit.RoundFractionalValues = 'off';
    gradientDeadEdit.Tooltip = 'Gradient switching dead time added to Ta when calculating the F2 spectral width.';
    plusOffsetEdit = labeledSpinner(controls, 5, '+Ga offset', ...
        resultParameter(result, 'plusOffset', 0), [0 Inf], 1, @processingSettingsChanged);
    plusOffsetEdit.Tag = 'plusOffset';
    minusOffsetEdit = labeledSpinner(controls, 6, '-Ga offset', ...
        resultParameter(result, 'minusOffset', 0), [0 Inf], 1, @processingSettingsChanged);
    minusOffsetEdit.Tag = 'minusOffset';
    sumShiftEdit = labeledSpinner(controls, 7, 'Sum F1 shift', ...
        resultParameter(result, 'sumPlusShift', 0), [-Inf Inf], 0.25, @processingSettingsChanged);
    sumShiftEdit.Tag = 'sumPlusShift';
    sumShiftEdit.RoundFractionalValues = 'off';
    sumShiftEdit.Tooltip = ['Additional fractional F1-point shift applied to +Ga after automatic alignment. ' ...
        'It affects only the coherent +Ga/-Ga sum, not the standalone spectra.'];

    previewPanel = uipanel(rootGrid, 'Title', '2D Processing and Projection Preview');
    previewPanel.Layout.Row = 1;
    previewPanel.Layout.Column = 2;
    previewGrid = uigridlayout(previewPanel, [3 1]);
    previewGrid.RowHeight = {'1x', 160, 190};
    spectrumAxes = uiaxes(previewGrid);
    spectrumAxes.Tag = 'EPSI2DSpectrumAxes';
    spectrumAxes.Layout.Row = 1;
    spectrumColorbar = [];
    profileAxes = uiaxes(previewGrid);
    profileAxes.Layout.Row = 2;
    projectionAxes = uiaxes(previewGrid);
    projectionAxes.Layout.Row = 3;

    spatialWindowChanged();
    f2WindowChanged();
    f1Window2DChanged();
    f2Window2DChanged();
    updatePhaseControlState();
    setappdata(projectionFigure, 'EPSISetFn1', @setFn1FromMain);
    setappdata(projectionFigure, 'EPSISetFn2', @setFn2FromMain);
    setappdata(projectionFigure, 'EPSIInputFidFolder', inputFidFolder);
    setappdata(projectionFigure, 'EPSIBlock', result.params.block);
    if strcmp(spectrumDrop.Value, 'Phase-sensitive')
        applyProjectionPhase('', []);
    else
        refreshPreview();
    end

    function layerChanged(source, ~)
        if source == firstLayerEdit && firstLayerEdit.Value > lastLayerEdit.Value
            lastLayerEdit.Value = firstLayerEdit.Value;
        elseif source == lastLayerEdit && lastLayerEdit.Value < firstLayerEdit.Value
            firstLayerEdit.Value = lastLayerEdit.Value;
        end
        refreshPreview();
    end

    function mapPlotChanged(~, ~)
        if strcmp(plotDrop.Value, 'Contour')
            levelsEdit.Enable = 'on';
        else
            levelsEdit.Enable = 'off';
        end
        refreshPreview();
    end

    function spectrumChanged(~, ~)
        updatePhaseControlState();
        if strcmp(spectrumDrop.Value, 'Phase-sensitive')
            applyProjectionPhase('', []);
        else
            refreshPreview();
        end
    end

    function phaseSettingsChanged(~, ~)
        if strcmp(spectrumDrop.Value, 'Phase-sensitive')
            applyProjectionPhase('', []);
        end
    end

    function phaseSliderChanging(source, event)
        applyProjectionPhase(source.Tag, event.Value);
    end

    function phaseSliderChanged(source, event)
        source.Value = event.Value;
        applyProjectionPhase(source.Tag, event.Value);
    end

    function applyProjectionPhase(changedTag, changedValue)
        phaseValues = [phase0Slider.Value, phase1F1Slider.Value, phase1F2Slider.Value];
        switch changedTag
            case 'phase0'
                phaseValues(1) = changedValue;
            case 'phase1f1'
                phaseValues(2) = changedValue;
            case 'phase1f2'
                phaseValues(3) = changedValue;
        end
        updatePhaseLabels(phaseValues);
        if ~strcmp(spectrumDrop.Value, 'Phase-sensitive')
            return;
        end
        try
            phaseResult = restoreOriginalAutoPhase(state.result);
            params = phaseResult.params;
            params.spectrumMode = 'phase-sensitive';
            params.autoPhase = autoPhaseCheck.Value;
            params.phase0Degrees = phaseValues(1);
            params.phase1F1Degrees = phaseValues(2);
            params.phase1F2Degrees = phaseValues(3);
            state.result = rephaseEPSIResult(phaseResult, params);
            refreshPreview();
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function phaseResult = restoreOriginalAutoPhase(phaseResult)
        infoFields = {'phaseInfoPlus', 'phaseInfoMinus', 'phaseInfoSum'};
        for infoIndex = 1:numel(infoFields)
            fieldName = infoFields{infoIndex};
            if isfield(state.phaseReference, fieldName)
                phaseResult.(fieldName) = state.phaseReference.(fieldName);
            end
        end
    end

    function updatePhaseLabels(phaseValues)
        phase0Label.Text = sprintf('P0 %.0f', phaseValues(1));
        phase1F1Label.Text = sprintf('F1 P1 %.0f', phaseValues(2));
        phase1F2Label.Text = sprintf('F2 P1 %.0f', phaseValues(3));
    end

    function updatePhaseControlState()
        if strcmp(spectrumDrop.Value, 'Phase-sensitive')
            enabled = 'on';
        else
            enabled = 'off';
        end
        autoPhaseCheck.Enable = enabled;
        phase0Slider.Enable = enabled;
        phase1F1Slider.Enable = enabled;
        phase1F2Slider.Enable = enabled;
    end

    function f1Window2DChanged(varargin)
        configure2DWindow(f1Window2DDrop, f1Parameter2DLabel, ...
            f1Parameter2DEdit, 8012.82051282);
        refreshPreview();
    end

    function f2Window2DChanged(varargin)
        configure2DWindow(f2Window2DDrop, f2Parameter2DLabel, ...
            f2Parameter2DEdit, state.result.swF2);
        refreshPreview();
    end

    function configure2DWindow(dropdown, parameterLabel, parameterEdit, spectralWidth)
        switch dropdown.Value
            case 'None'
                parameterLabel.Text = 'Parameter';
                parameterEdit.Enable = 'off';
            case 'Exponential'
                parameterLabel.Text = 'LB (Hz)';
                parameterEdit.Limits = [0 spectralWidth];
                parameterEdit.Step = 0.5;
                parameterEdit.Value = min(state.window2DDefaults.Exponential, spectralWidth);
                parameterEdit.Enable = 'on';
            case 'Gaussian'
                parameterLabel.Text = 'Sigma fraction';
                parameterEdit.Limits = [0.02 1];
                parameterEdit.Step = 0.02;
                parameterEdit.Value = state.window2DDefaults.Gaussian;
                parameterEdit.Enable = 'on';
            case 'Cosine-bell'
                parameterLabel.Text = 'Exponent';
                parameterEdit.Limits = [0.1 8];
                parameterEdit.Step = 0.1;
                parameterEdit.Value = state.window2DDefaults.CosineBell;
                parameterEdit.Enable = 'on';
            case 'Sinc'
                parameterLabel.Text = 'Sinc scale';
                parameterEdit.Limits = [0.1 4];
                parameterEdit.Step = 0.05;
                parameterEdit.Value = state.window2DDefaults.Sinc;
                parameterEdit.Enable = 'on';
        end
    end

    function spatialWindowChanged(varargin)
        switch spatialWindowDrop.Value
            case {'Uniform', 'Hann', 'Hamming'}
                spatialParameterLabel.Text = 'Parameter';
                spatialParameterEdit.Enable = 'off';
            case 'Tukey'
                spatialParameterLabel.Text = 'Alpha';
                spatialParameterEdit.Limits = [0 1];
                spatialParameterEdit.Step = 0.05;
                spatialParameterEdit.Value = state.spatialDefaults.Tukey;
                spatialParameterEdit.Enable = 'on';
            case 'Gaussian'
                spatialParameterLabel.Text = 'Sigma fraction';
                spatialParameterEdit.Limits = [0.02 1];
                spatialParameterEdit.Step = 0.02;
                spatialParameterEdit.Value = state.spatialDefaults.Gaussian;
                spatialParameterEdit.Enable = 'on';
        end
        refreshPreview();
    end

    function f2WindowChanged(varargin)
        switch f2WindowDrop.Value
            case 'None'
                f2ParameterLabel.Text = 'Parameter';
                f2ParameterEdit.Enable = 'off';
            case 'Exponential'
                f2ParameterLabel.Text = 'LB (Hz)';
                f2ParameterEdit.Limits = [0 state.result.swF2];
                f2ParameterEdit.Step = 0.5;
                f2ParameterEdit.Value = min(state.f2Defaults.Exponential, state.result.swF2);
                f2ParameterEdit.Enable = 'on';
            case 'Gaussian'
                f2ParameterLabel.Text = 'Sigma fraction';
                f2ParameterEdit.Limits = [0.02 1];
                f2ParameterEdit.Step = 0.02;
                f2ParameterEdit.Value = state.f2Defaults.Gaussian;
                f2ParameterEdit.Enable = 'on';
            case 'Cosine-bell'
                f2ParameterLabel.Text = 'Exponent';
                f2ParameterEdit.Limits = [0.1 8];
                f2ParameterEdit.Step = 0.1;
                f2ParameterEdit.Value = state.f2Defaults.CosineBell;
                f2ParameterEdit.Enable = 'on';
            case 'Sinc'
                f2ParameterLabel.Text = 'Sinc scale';
                f2ParameterEdit.Limits = [0.1 4];
                f2ParameterEdit.Step = 0.05;
                f2ParameterEdit.Value = state.f2Defaults.Sinc;
                f2ParameterEdit.Enable = 'on';
        end
        refreshPreview();
    end

    function selectAllLayers(~, ~)
        firstLayerEdit.Value = 1;
        lastLayerEdit.Value = nF1;
        refreshPreview();
    end

    function browseOutput(~, ~)
        startFolder = char(outputEdit.Value);
        if isempty(startFolder) || exist(startFolder, 'dir') ~= 7
            startFolder = fileparts(inputFidFolder);
        end
        selected = uigetdir(startFolder, 'Select projection output folder');
        if ~isequal(selected, 0)
            outputEdit.Value = selected;
            figure(projectionFigure);
        end
    end

    function diagnoseGaData(~, ~)
        try
            current = state.result.params;
            plusOffsets = unique(round(current.plusOffset + (-4:2:4)), 'stable');
            plusOffsets(plusOffsets < 0) = 0;
            minusOffsets = unique(round(current.minusOffset + (-4:2:4)), 'stable');
            minusOffsets(minusOffsets < 0) = 0;
            sumShifts = current.sumPlusShift;
            candidateCount = numel(plusOffsets) * numel(minusOffsets) * numel(sumShifts);
            diagnosticDir = fullfile(ensureOutputFolder(), 'diagnostic');
            statusArea.Value = {sprintf('Diagnosing +/-Ga offsets (%d candidates)...', candidateCount)};
            progressDlg = createProgressDialog('Diagnosing +/-Ga offsets', candidateCount);
            cleanupProgress = onCleanup(@() closeProgressDialog(progressDlg));
            report = diagnoseEPSIParams(inputFidFolder, current, ...
                'OutputDir', diagnosticDir, ...
                'PlusOffsetValues', plusOffsets, ...
                'MinusOffsetValues', minusOffsets, ...
                'SumPlusShiftValues', sumShifts, ...
                'ProgressFcn', @(trial, total, ~) updateProgressDialog( ...
                    progressDlg, trial, total, 'Scanning'));
            clear cleanupProgress;
            if report.canceled
                statusArea.Value = {sprintf('Diagnosis canceled after %d / %d candidates.', ...
                    report.trialCount, report.candidateCount)};
                return;
            end
            if isempty(report.best)
                error('Diagnosis did not find a valid parameter set.');
            end
            applyDeepResult(report.best.params);
            statusArea.Value = {
                sprintf('Diagnosis best score %.4g', report.best.score.total)
                sprintf('+Ga offset=%d, -Ga offset=%d, sum shift=%.4g', ...
                    report.best.params.plusOffset, report.best.params.minusOffset, ...
                    report.best.params.sumPlusShift)
                sprintf('Tail: sum %.4g, +Ga %.4g, -Ga %.4g', ...
                    report.best.score.tailRatio, report.best.score.plusTailRatio, ...
                    report.best.score.minusTailRatio)
                sprintf('Saved: %s', diagnosticDir)
            };
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function processingSettingsChanged(~, ~)
        try
            params = state.result.params;
            params.fn1 = round(fn1Edit.Value);
            params.fn2 = round(fn2Edit.Value);
            params.receiverDelay = receiverDelayEdit.Value * 1e-6;
            params.gradientDeadTime = gradientDeadEdit.Value * 1e-6;
            params.plusOffset = round(plusOffsetEdit.Value);
            params.minusOffset = round(minusOffsetEdit.Value);
            params.sumPlusShift = sumShiftEdit.Value;
            applyDeepResult(params, false);
        catch ME
            syncProcessingControls();
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function setFn1FromMain(value)
        params = state.result.params;
        params.fn1 = value;
        applyDeepResult(params, false);
    end

    function syncProcessingControls()
        fn1Edit.Value = resultParameter(state.result, 'fn1', nF1);
        fn2Edit.Value = resultParameter(state.result, 'fn2', size(state.result.SigMinus, 2));
        receiverDelayEdit.Value = resultParameter(state.result, 'receiverDelay', 0) * 1e6;
        gradientDeadEdit.Value = resultParameter(state.result, 'gradientDeadTime', 0) * 1e6;
        plusOffsetEdit.Value = resultParameter(state.result, 'plusOffset', 0);
        minusOffsetEdit.Value = resultParameter(state.result, 'minusOffset', 0);
        sumShiftEdit.Value = resultParameter(state.result, 'sumPlusShift', 0);
    end

    function setFn2FromMain(value)
        params = state.result.params;
        params.fn2 = value;
        applyDeepResult(params, false);
    end

    function optimizeGaData(~, ~)
        try
            current = state.result.params;
            current.fn1 = round(fn1Edit.Value);
            fn1Values = epsiFn1Candidates(current.fn1);
            plusOffsets = unique(max(0, round(current.plusOffset + [-2 0 2])), 'stable');
            minusOffsets = unique(max(0, round(current.minusOffset + [-2 0 2])), 'stable');
            sumShifts = current.sumPlusShift;
            candidateCount = numel(fn1Values) * numel(plusOffsets) ...
                * numel(minusOffsets) * numel(sumShifts);
            optimizationDir = fullfile(ensureOutputFolder(), 'optimization');
            statusArea.Value = {sprintf('Optimizing +/-Ga without windowing (%d candidates)...', ...
                candidateCount)
                sprintf('fn1 search: %d to %d (initial %d)', ...
                    min(fn1Values), max(fn1Values), current.fn1)};
            progressDlg = createProgressDialog('Optimizing +/-Ga', candidateCount);
            cleanupProgress = onCleanup(@() closeProgressDialog(progressDlg));
            report = optimizeEPSIParams(inputFidFolder, ...
                'OutputDir', optimizationDir, ...
                'Blocks', current.block, ...
                'Np1Values', current.np1, ...
                'StepValues', current.step, ...
                'PlusOffsetValues', plusOffsets, ...
                'MinusOffsetValues', minusOffsets, ...
                'SumPlusShiftValues', sumShifts, ...
                'Fn1Values', fn1Values, ...
                'Np2', current.np2, ...
                'Fn2', current.fn2, ...
                'Ta', current.Ta, ...
                'ReceiverDelay', current.receiverDelay, ...
                'GradientDeadTime', current.gradientDeadTime, ...
                'AutoShearAlign', current.autoShearAlign, ...
                'MaxRows', candidateCount, ...
                'ProgressFcn', @(trial, total, ~) updateProgressDialog( ...
                    progressDlg, trial, total, 'Scanning'));
            clear cleanupProgress;
            if report.canceled
                statusArea.Value = {sprintf('Optimization canceled after %d / %d candidates.', ...
                    report.trialCount, report.candidateCount)};
                return;
            end
            if isempty(report.best)
                error('Optimization did not find a valid parameter set.');
            end
            applyDeepResult(report.best.params);
            statusArea.Value = {
                sprintf('Optimization best score %.4g', report.best.score.total)
                sprintf('fn1=%d, +Ga offset=%d, -Ga offset=%d, sum shift=%.4g', ...
                    report.best.params.fn1, report.best.params.plusOffset, ...
                    report.best.params.minusOffset, report.best.params.sumPlusShift)
                sprintf('F1/F2 FWHM %.4g / %.4g; F1/F2 peaks %d / %d', ...
                    report.best.score.f1Fwhm, report.best.score.f2Fwhm, ...
                    report.best.score.f1PeakCount, report.best.score.f2PeakCount)
                sprintf('Scanned %d / %d candidates', report.trialCount, report.candidateCount)
                sprintf('fn1 search: %d to %d (initial %d)', ...
                    min(fn1Values), max(fn1Values), current.fn1)
                sprintf('Saved: %s', optimizationDir)
            };
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function optimize2DWindow(~, ~)
        try
            optimizationDir = fullfile(ensureOutputFolder(), ...
                '2d_window_optimization');
            candidateCount = 169;
            statusArea.Value = {sprintf('Optimizing 2D F1/F2 windows (%d candidates)...', ...
                candidateCount)};
            progressDlg = createProgressDialog('Optimizing 2D windows', candidateCount);
            cleanupProgress = onCleanup(@() closeProgressDialog(progressDlg));
            report = optimizeEPSI2DWindow(state.result, ...
                'OutputDir', optimizationDir, ...
                'ProgressFcn', @(trial, total, ~) updateProgressDialog( ...
                    progressDlg, trial, total, 'Scoring'));
            clear cleanupProgress;
            if report.canceled
                statusArea.Value = {sprintf('2D window optimization canceled after %d / %d candidates.', ...
                    report.trialCount, report.candidateCount)};
                return;
            end
            if isempty(report.best)
                error('2D window optimization did not find a valid candidate.');
            end
            f1Window2DDrop.Value = report.best.f1Window;
            configure2DWindow(f1Window2DDrop, f1Parameter2DLabel, ...
                f1Parameter2DEdit, 8012.82051282);
            f1Parameter2DEdit.Value = report.best.f1Parameter;
            f2Window2DDrop.Value = report.best.f2Window;
            configure2DWindow(f2Window2DDrop, f2Parameter2DLabel, ...
                f2Parameter2DEdit, state.result.swF2);
            f2Parameter2DEdit.Value = report.best.f2Parameter;
            refreshPreview();
            statusArea.Value = {
                sprintf('Best 2D window score %.4g', report.best.score.total)
                sprintf('F1: %s (%.4g)', report.best.f1Window, ...
                    report.best.f1Parameter)
                sprintf('F2: %s (%.4g)', report.best.f2Window, ...
                    report.best.f2Parameter)
                sprintf('F1/F2 FWHM %.4g / %.4g; peaks %d / %d', ...
                    report.best.score.f1Fwhm, report.best.score.f2Fwhm, ...
                    report.best.score.f1PeakCount, report.best.score.f2PeakCount)
                sprintf('Saved: %s', optimizationDir)
            };
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function applyDeepResult(params, showSum)
        if nargin < 2
            showSum = true;
        end
        params.spectrumMode = lower(char(spectrumDrop.Value));
        params.autoPhase = autoPhaseCheck.Value;
        params.phase0Degrees = phase0Slider.Value;
        params.phase1F1Degrees = phase1F1Slider.Value;
        params.phase1F2Degrees = phase1F2Slider.Value;
        updatedResult = processEPSIData(inputFidFolder, params);
        previousNF1 = nF1;
        selectedLayers = [firstLayerEdit.Value, lastLayerEdit.Value];
        state.result = updatedResult;
        state.phaseReference = state.result;
        nF1 = size(state.result.SigMinus, 1);
        if nF1 ~= previousNF1
            selectedLayers = 1 + round((selectedLayers - 1) ...
                .* (nF1 - 1) ./ max(1, previousNF1 - 1));
        end
        expandedLimit = [1 max([nF1, firstLayerEdit.Limits(2), lastLayerEdit.Limits(2)])];
        firstLayerEdit.Limits = expandedLimit;
        lastLayerEdit.Limits = expandedLimit;
        firstLayerEdit.Value = min(nF1, max(1, selectedLayers(1)));
        lastLayerEdit.Value = min(nF1, max(firstLayerEdit.Value, selectedLayers(2)));
        firstLayerEdit.Limits = [1 nF1];
        lastLayerEdit.Limits = [1 nF1];
        syncProcessingControls();
        if showSum
            dataDrop.Value = '+Ga + -Ga';
        end
        refreshPreview();
        if ~isempty(resultChangedFcn)
            resultChangedFcn(state.result);
        end
    end

    function outputFolder = ensureOutputFolder()
        outputFolder = char(outputEdit.Value);
        if isempty(outputFolder)
            [parentFolder, inputName] = fileparts(inputFidFolder);
            outputFolder = fullfile(parentFolder, 'processed', inputName);
            outputEdit.Value = outputFolder;
        end
    end

    function dlg = createProgressDialog(titleText, candidateCount)
        dlg = uiprogressdlg(projectionFigure, ...
            'Title', titleText, ...
            'Message', sprintf('Scanning 0 / %d candidates', candidateCount), ...
            'Value', 0, 'Indeterminate', 'off', 'Cancelable', 'on');
    end

    function cancelRequested = updateProgressDialog(dlg, trial, total, actionText)
        cancelRequested = true;
        if isempty(dlg) || ~isvalid(dlg)
            return;
        end
        dlg.Value = min(1, max(0, trial / max(1, total)));
        dlg.Message = sprintf('%s %d / %d candidates', actionText, trial, total);
        drawnow limitrate;
        cancelRequested = dlg.CancelRequested;
    end

    function closeProgressDialog(dlg)
        if ~isempty(dlg) && isvalid(dlg)
            close(dlg);
        end
    end

    function refreshPreview(varargin)
        try
            [spectrum, displayName, isPhaseSensitive] = selectedSpectrum();
            projection = currentProjection(spectrum);
            state.cachedSpectrum = spectrum;
            state.cachedDisplayName = displayName;
            state.cachedIsPhaseSensitive = isPhaseSensitive;
            drawSpectrumMap(spectrum, displayName, isPhaseSensitive, projection);
            refreshProjectionPanels(spectrum, displayName, isPhaseSensitive, projection);
            drawnow limitrate;
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function drawSpectrumMap(spectrum, displayName, isPhaseSensitive, projection)
        cla(spectrumAxes, 'reset');
        levelCount = max(1, round(levelsEdit.Value));
        if strcmp(plotDrop.Value, 'Contour')
            if isPhaseSensitive
                contour(spectrumAxes, spectrum, signedContourLevels(spectrum, levelCount), ...
                    'LineWidth', 0.8);
            else
                contour(spectrumAxes, spectrum, levelCount, 'LineWidth', 0.8);
            end
            view(spectrumAxes, 2);
            axis(spectrumAxes, 'tight');
        else
            map = imagesc(spectrumAxes, 1:size(spectrum, 2), ...
                1:size(spectrum, 1), spectrum);
            map.HitTest = 'off';
            axis(spectrumAxes, 'xy');
            axis(spectrumAxes, 'tight');
        end
        if isPhaseSensitive
            peak = max(abs(spectrum(:)), [], 'omitnan');
            if isfinite(peak) && peak > 0
                clim(spectrumAxes, [-peak peak]);
            end
        end
        spectrumColorbar = colorbar(spectrumAxes);
        hold(spectrumAxes, 'on');
        xLimits = [1 size(spectrum, 2)];
        state.firstBoundary = line(spectrumAxes, xLimits, ...
            [projection.firstLayer projection.firstLayer], ...
            'Color', [0.85 0.15 0.1], 'LineWidth', 2.5, ...
            'HitTest', 'on', 'PickableParts', 'all', ...
            'ButtonDownFcn', @(~, ~) beginBoundaryDrag('first'));
        state.lastBoundary = line(spectrumAxes, xLimits, ...
            [projection.lastLayer projection.lastLayer], ...
            'Color', [0.85 0.15 0.1], 'LineWidth', 2.5, ...
            'HitTest', 'on', 'PickableParts', 'all', ...
            'ButtonDownFcn', @(~, ~) beginBoundaryDrag('last'));
        hold(spectrumAxes, 'off');
        title(spectrumAxes, displayName);
        xlabel(spectrumAxes, 'F2 point');
        ylabel(spectrumAxes, 'F1 spatial layer');
        spectrumAxes.Tag = 'EPSI2DSpectrumAxes';
    end

    function beginBoundaryDrag(boundaryName)
        state.draggingBoundary = boundaryName;
        state.lastDragLayer = NaN;
        state.dragTimer = tic;
        projectionFigure.WindowButtonMotionFcn = @dragBoundary;
        projectionFigure.WindowButtonUpFcn = @endBoundaryDrag;
        projectionFigure.Pointer = 'fleur';
    end

    function dragBoundary(~, ~)
        if isempty(state.draggingBoundary)
            return;
        end
        point = spectrumAxes.CurrentPoint;
        layer = min(nF1, max(1, round(point(1, 2))));
        if strcmp(state.draggingBoundary, 'first')
            layer = min(layer, round(lastLayerEdit.Value));
            firstLayerEdit.Value = layer;
            updateBoundaryLine(state.firstBoundary, layer);
        else
            layer = max(layer, round(firstLayerEdit.Value));
            lastLayerEdit.Value = layer;
            updateBoundaryLine(state.lastBoundary, layer);
        end
        if isequal(layer, state.lastDragLayer)
            return;
        end
        state.lastDragLayer = layer;
        drawnow limitrate nocallbacks;
        if isempty(state.cachedSpectrum) || toc(state.dragTimer) < 0.05
            return;
        end
        try
            projection = currentProjection(state.cachedSpectrum);
            updateDragPanels(projection);
            state.dragTimer = tic;
            drawnow limitrate nocallbacks;
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function endBoundaryDrag(~, ~)
        state.draggingBoundary = '';
        projectionFigure.WindowButtonMotionFcn = [];
        projectionFigure.WindowButtonUpFcn = [];
        projectionFigure.Pointer = 'arrow';
        refreshPreview();
    end

    function updateDragPanels(projection)
        weightPeak = max(projection.spatialWeights);
        if ~isfinite(weightPeak) || weightPeak <= 0
            weightPeak = 1;
        end
        if ~isempty(state.profileWeightLine) && isvalid(state.profileWeightLine)
            state.profileWeightLine.XData = projection.layerIndices;
            state.profileWeightLine.YData = projection.spatialWeights ./ weightPeak ...
                .* state.profileScale;
        end
        if state.cachedIsPhaseSensitive
            rawDisplay = real(projection.rawProjection);
            finalDisplay = real(projection.projection);
        else
            rawDisplay = abs(projection.rawProjection);
            finalDisplay = abs(projection.projection);
        end
        if ~isempty(state.projectionRawLine) && isvalid(state.projectionRawLine)
            state.projectionRawLine.XData = 1:numel(rawDisplay);
            state.projectionRawLine.YData = rawDisplay;
        end
        if ~isempty(state.projectionFinalLine) && isvalid(state.projectionFinalLine)
            state.projectionFinalLine.XData = 1:numel(finalDisplay);
            state.projectionFinalLine.YData = finalDisplay;
        end
        statusArea.Value = {
            sprintf('Layers %d:%d (%d of %d)', projection.firstLayer, ...
                projection.lastLayer, numel(projection.layerIndices), nF1)
            'Dragging: release the mouse for the final redraw.'
        };
    end

    function updateBoundaryLine(boundary, layer)
        if ~isempty(boundary) && isvalid(boundary)
            boundary.YData = [layer layer];
        end
    end

    function refreshProjectionPanels(spectrum, displayName, isPhaseSensitive, projection)
        spatialProfile = sum(abs(spectrum), 2);
        cla(profileAxes, 'reset');
        plot(profileAxes, 1:nF1, spatialProfile, 'Color', [0.25 0.35 0.75]);
        hold(profileAxes, 'on');
        scale = max(spatialProfile, [], 'omitnan');
        if ~isfinite(scale) || scale <= 0
            scale = 1;
        end
        weightPeak = max(projection.spatialWeights);
        if ~isfinite(weightPeak) || weightPeak <= 0
            weightPeak = 1;
        end
        state.profileWeightLine = plot(profileAxes, projection.layerIndices, ...
            projection.spatialWeights ./ weightPeak .* scale, ...
            'Color', [0.85 0.15 0.1], 'LineWidth', 1.5);
        state.profileScale = scale;
        hold(profileAxes, 'off');
        axis(profileAxes, 'tight');
        title(profileAxes, 'Spatial profile and selected-layer weights');
        xlabel(profileAxes, 'F1 spatial layer');
        ylabel(profileAxes, 'Intensity');
        legend(profileAxes, {'Spatial profile', 'Window weights'}, ...
            'Location', 'northeast');

        cla(projectionAxes, 'reset');
        if isPhaseSensitive
            rawDisplay = real(projection.rawProjection);
            finalDisplay = real(projection.projection);
        else
            rawDisplay = abs(projection.rawProjection);
            finalDisplay = abs(projection.projection);
        end
        state.projectionRawLine = plot(projectionAxes, rawDisplay, ...
            'Color', [0.65 0.65 0.65]);
        hold(projectionAxes, 'on');
        state.projectionFinalLine = plot(projectionAxes, finalDisplay, ...
            'Color', [0.1 0.45 0.8], 'LineWidth', 1.2);
        hold(projectionAxes, 'off');
        axis(projectionAxes, 'tight');
        title(projectionAxes, sprintf('%s F2 projection', displayName));
        xlabel(projectionAxes, 'F2 point');
        ylabel(projectionAxes, 'Intensity');
        legend(projectionAxes, {'Unwindowed selected layers', 'Exported projection'}, ...
            'Location', 'northeast');

        statusArea.Value = {
            sprintf('Layers %d:%d (%d of %d)', projection.firstLayer, ...
                projection.lastLayer, numel(projection.layerIndices), nF1)
            'Drag either red line to change the selected layer range.'
            sprintf('2D F1/F2 windows: %s / %s', ...
                f1Window2DDrop.Value, f2Window2DDrop.Value)
            sprintf('Spatial: %s, parameter %.4g', spatialWindowDrop.Value, ...
                spatialParameterEdit.Value)
            sprintf('F2 time: %s, parameter %.4g', f2WindowDrop.Value, ...
                f2ParameterEdit.Value)
            'The 1D export reproduces the blue projection.'
        };
    end

    function projection = currentProjection(spectrum)
        projection = computeEPSIProjection(spectrum, firstLayerEdit.Value, ...
            lastLayerEdit.Value, ...
            'SpatialWindow', char(spatialWindowDrop.Value), ...
            'SpatialParameter', spatialParameterEdit.Value, ...
            'NormalizeSpatialWeights', normalizeCheck.Value, ...
            'F2Window', char(f2WindowDrop.Value), ...
            'F2Parameter', f2ParameterEdit.Value, ...
            'SwF2', state.result.swF2, ...
            'ProjectionMode', char(projectionDrop.Value));
    end

    function [spectrum, displayName, isPhaseSensitive] = selectedSpectrum()
        [windowed, displayName, isPhaseSensitive] = selectedWindowed2D();
        if isPhaseSensitive
            spectrum = real(windowed.complexSpectrum);
            displayName = [displayName ' phase-sensitive'];
        else
            spectrum = abs(windowed.complexSpectrum);
        end
    end

    function [windowed, displayName, isPhaseSensitive, selectedFn1] = selectedWindowed2D()
        isPhaseSensitive = strcmp(spectrumDrop.Value, 'Phase-sensitive');
        switch dataDrop.Value
            case '+Ga'
                displayName = '+Ga';
                fieldName = chooseField(isPhaseSensitive, ...
                    'varianPlusPhaseSensitive', 'varianPlusOffset');
                selectedFn1 = state.result.params.fn1;
            case '-Ga'
                displayName = '-Ga';
                fieldName = chooseField(isPhaseSensitive, ...
                    'varianMinusPhaseSensitive', 'varianMinus');
                selectedFn1 = state.result.params.fn1;
            otherwise
                displayName = '+Ga + -Ga';
                fieldName = chooseField(isPhaseSensitive, ...
                    'varianSumPhaseSensitive', 'varianSum');
                if isfield(state.result, 'fn1Sum')
                    selectedFn1 = state.result.fn1Sum;
                else
                    selectedFn1 = state.result.params.fn1;
                end
        end
        if ~isfield(state.result, fieldName)
            error('Selected 2D time-domain data are unavailable. Process the dataset first.');
        end
        windowed = applyEPSI2DWindow(state.result.(fieldName), ...
            'Fn1', selectedFn1, ...
            'Fn2', state.result.params.fn2, ...
            'SwF1', 8012.82051282, ...
            'SwF2', state.result.swF2, ...
            'F1Window', char(f1Window2DDrop.Value), ...
            'F1Parameter', f1Parameter2DEdit.Value, ...
            'F2Window', char(f2Window2DDrop.Value), ...
            'F2Parameter', f2Parameter2DEdit.Value);
    end

    function export2DData(~, ~)
        try
            [windowed, displayName, isPhaseSensitive, selectedFn1] = selectedWindowed2D();
            outputFolder = ensureOutputFolder();
            if isPhaseSensitive
                displayName = [displayName ' phase-sensitive'];
            end
            exportLabel = sprintf('%s_F1%s_F2%s', displayName, ...
                f1Window2DDrop.Value, f2Window2DDrop.Value);
            paths = exportEPSIResults(state.result, outputFolder, inputFidFolder, ...
                exportLabel, windowed.timeData, ...
                'ProjectRoot', projectRoot, 'Fn1', selectedFn1);
            statusArea.Value = [
                {
                sprintf('Exported current windowed 2D fid: %s', displayName)
                sprintf('F1 window: %s (%.4g)', f1Window2DDrop.Value, ...
                    f1Parameter2DEdit.Value)
                sprintf('F2 window: %s (%.4g)', f2Window2DDrop.Value, ...
                    f2Parameter2DEdit.Value)
                }
                paths.current2D.validation.messages(:)
                {sprintf('Output: %s', paths.current2D.outputFidFolder)}
            ];
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function export2DSVG(~, ~)
        try
            outputFolder = ensureOutputFolder();
            if ~isfolder(outputFolder)
                mkdir(outputFolder);
            end
            [~, inputName] = fileparts(inputFidFolder);
            if isempty(inputName)
                inputName = 'EPSI';
            end
            plotName = regexprep([dataDrop.Value '_' spectrumDrop.Value], '[^a-zA-Z0-9_-]', '_');
            filename = sprintf('%s_block%d_%s_2D.svg', inputName, ...
                state.result.params.block, plotName);
            outputPath = fullfile(outputFolder, filename);
            exportEPSISpectrumSVG(spectrumAxes, outputPath, spectrumColorbar);
            statusArea.Value = {'Exported current 2D plot as SVG.'; sprintf('Output: %s', outputPath)};
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end

    function exportProjection(~, ~)
        try
            [spectrum, displayName, isPhaseSensitive] = selectedSpectrum();
            projection = currentProjection(spectrum);
            if isPhaseSensitive
                displayedProjection = real(projection.projection);
            else
                displayedProjection = abs(projection.projection);
            end
            outputFolder = ensureOutputFolder();
            exportName = sprintf('%s_L%d-%d_2D%s-%s_%s_%s', displayName, ...
                projection.firstLayer, projection.lastLayer, ...
                f1Window2DDrop.Value, f2Window2DDrop.Value, ...
                spatialWindowDrop.Value, f2WindowDrop.Value);
            info = exportEPSIProjection(state.result, outputFolder, inputFidFolder, ...
                exportName, displayedProjection, 'ProjectRoot', projectRoot);
            statusArea.Value = {
                sprintf('Exported layers %d:%d as a 1D Varian fid.', ...
                    projection.firstLayer, projection.lastLayer)
                sprintf('Spatial window: %s (%.4g)', spatialWindowDrop.Value, ...
                    spatialParameterEdit.Value)
                sprintf('F2 time window: %s (%.4g)', f2WindowDrop.Value, ...
                    f2ParameterEdit.Value)
                sprintf('Output: %s', info.outputFidFolder)
            };
        catch ME
            statusArea.Value = splitlines(getReport(ME, 'basic', 'hyperlinks', 'off'));
        end
    end
end

function dropdown = labeledDropDown(parent, row, labelText, items, value, callback)
    label = uilabel(parent, 'Text', labelText);
    label.Layout.Row = row;
    label.Layout.Column = 1;
    dropdown = uidropdown(parent, 'Items', items, 'Value', value, ...
        'ValueChangedFcn', callback);
    dropdown.Layout.Row = row;
    dropdown.Layout.Column = [2 3];
end

function spinner = labeledSpinner(parent, row, labelText, value, limits, step, callback, roundFractional)
    label = uilabel(parent, 'Text', labelText);
    label.Layout.Row = row;
    label.Layout.Column = 1;
    if nargin < 8
        roundFractional = step >= 1 && step == round(step);
    end
    rounding = 'on';
    if ~roundFractional
        rounding = 'off';
    end
    spinner = uispinner(parent, 'Value', value, 'Limits', limits, ...
        'Step', step, 'RoundFractionalValues', rounding, ...
        'ValueChangedFcn', callback);
    spinner.Layout.Row = row;
    spinner.Layout.Column = [2 3];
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

function value = resultParameter(result, fieldName, defaultValue)
    value = defaultValue;
    if isfield(result, 'params') && isfield(result.params, fieldName)
        candidate = result.params.(fieldName);
        if ~isempty(candidate)
            value = candidate;
        end
    end
end

function fieldName = chooseField(condition, trueField, falseField)
    if condition
        fieldName = trueField;
    else
        fieldName = falseField;
    end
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
    levels = unique([-fliplr(positiveLevels), positiveLevels]);
end
