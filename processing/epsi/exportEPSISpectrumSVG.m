function info = exportEPSISpectrumSVG(sourceAxes, outputPath, sourceColorbar)
%EXPORTEPSISPECTRUMSVG Export only the displayed 2D axes, including its view.
% Copy plot objects to ordinary axes for SVG support before MATLAB R2025a.
    if nargin < 3
        sourceColorbar = [];
    end
    if ~isscalar(sourceAxes) || ~isgraphics(sourceAxes, 'axes')
        error('EPSI:InvalidAxes', 'A valid scalar 2D axes is required.');
    end
    outputPath = char(outputPath);
    [folder, ~, extension] = fileparts(outputPath);
    if ~strcmpi(extension, '.svg')
        error('EPSI:InvalidSVGPath', 'The output filename must end in .svg.');
    end
    if ~isempty(folder) && ~isfolder(folder)
        mkdir(folder);
    end
    drawnow;
    position = getpixelposition(sourceAxes, true);
    width = max(800, round(position(3)));
    height = max(420, round(position(4)));
    fig = figure('Visible', 'off', 'Color', 'w', ...
        'Position', [100 100 width height], 'InvertHardcopy', 'off');
    cleanup = onCleanup(@() delete(fig));
    ax = axes('Parent', fig, 'Units', 'normalized', 'Position', [0.12 0.16 0.72 0.75]);
    copyobj(sourceAxes.Children, ax);
    properties = {'FontName', 'FontSize', 'FontWeight', 'FontAngle', ...
        'TickLabelInterpreter', 'TickDir', 'TickLength', 'LineWidth', 'Box', ...
        'Layer', 'Color', 'XColor', 'YColor', 'ZColor', 'XGrid', 'YGrid', 'ZGrid', ...
        'XMinorGrid', 'YMinorGrid', 'GridColor', 'GridAlpha', ...
        'XScale', 'YScale', 'ZScale', 'XDir', 'YDir', 'ZDir', ...
        'XTick', 'YTick', 'ZTick', ...
        'XLim', 'YLim', 'ZLim', 'CLim', 'View'};
    for index = 1:numel(properties)
        property = properties{index};
        ax.(property) = sourceAxes.(property);
    end
    for letter = 'XYZ'
        modeName = [letter 'TickLabelMode'];
        if strcmp(sourceAxes.(modeName), 'manual')
            labelName = [letter 'TickLabel'];
            ax.(labelName) = sourceAxes.(labelName);
        end
        rulerName = [letter 'Axis'];
        if isprop(sourceAxes.(rulerName), 'Exponent')
            ax.(rulerName).Exponent = sourceAxes.(rulerName).Exponent;
        end
    end
    colormap(ax, colormap(sourceAxes));
    copyText(sourceAxes.Title, ax.Title);
    copyText(sourceAxes.XLabel, ax.XLabel);
    copyText(sourceAxes.YLabel, ax.YLabel);
    copyText(sourceAxes.ZLabel, ax.ZLabel);
    if ~isempty(sourceColorbar) && isgraphics(sourceColorbar, 'colorbar')
        cb = colorbar(ax);
        properties = {'Limits', 'Ticks', 'TickLabelInterpreter', ...
            'FontName', 'FontSize', 'Color', 'LineWidth', 'Direction'};
        for index = 1:numel(properties)
            property = properties{index};
            cb.(property) = sourceColorbar.(property);
        end
        if strcmp(sourceColorbar.TickLabelsMode, 'manual')
            cb.TickLabels = sourceColorbar.TickLabels;
        end
        cb.Ruler.Exponent = sourceColorbar.Ruler.Exponent;
        copyText(sourceColorbar.Label, cb.Label);
    end
    drawnow;
    fig.PaperPositionMode = 'auto';
    % Painters preserves contour paths; this release may outline text glyphs.
    print(fig, outputPath, '-dsvg', '-painters'); %#ok<PRTPT>
    info = struct('outputPath', outputPath, 'xLimits', ax.XLim, ...
        'yLimits', ax.YLim, 'colorLimits', ax.CLim, 'width', width, 'height', height, ...
        'xLabel', ax.XLabel.String, 'yLabel', ax.YLabel.String);
    if ~isempty(sourceColorbar) && isgraphics(sourceColorbar, 'colorbar')
        info.colorbarExponent = cb.Ruler.Exponent;
    end
    clear cleanup;
end

function copyText(source, target)
    properties = {'String', 'Interpreter', 'FontName', 'FontSize', ...
        'FontWeight', 'FontAngle', 'Color', 'Rotation'};
    for index = 1:numel(properties)
        property = properties{index};
        target.(property) = source.(property);
    end
end
