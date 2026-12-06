function info = exportEPSIProjection(result, outputDir, inputFidFolder, displayName, projection, options)
%EXPORTEPSIPROJECTION Export the currently displayed F2 projection as a 1D fid.

    arguments
        result struct
        outputDir (1,:) char
        inputFidFolder (1,:) char
        displayName (1,:) char
        projection {mustBeNumeric, mustBeVector}
        options.ProjectRoot (1,:) char = fileparts(fileparts(mfilename('fullpath')))
    end

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end
    projection = double(projection(:).');
    if any(~isfinite(projection))
        error('The displayed projection contains NaN or Inf values.');
    end
    if ~isreal(projection)
        if isfield(result.params, 'spectrumMode') && ...
                strcmpi(result.params.spectrumMode, 'phase-sensitive')
            projection = real(projection);
        else
            projection = abs(projection);
        end
    end
    [timeData, reconstruction] = projectionToFID(projection);
    metadata = projectionVarianMetadata(inputFidFolder, result.swF2);

    [~, inputName] = fileparts(inputFidFolder);
    baseName = regexprep(inputName, '[^\w\-]+', '_');
    displayKey = regexprep(displayName, '[^\w\-]+', '_');
    displayKey = regexprep(displayKey, '_+', '_');
    displayKey = regexprep(displayKey, '^_|_$', '');
    if isempty(displayKey)
        displayKey = 'current';
    end
    outputFidFolder = fullfile(outputDir, sprintf( ...
        '%s_block%d_%s_F2_projection_1D.fid', ...
        baseName, result.params.block, displayKey));
    info = writeVarianFID(outputFidFolder, timeData, ...
        'dimension', '1d', ...
        'fn', 2 * numel(projection), ...
        'sw', result.swF2, ...
        'sfrq', metadata.sfrq, 'tn', metadata.tn, ...
        'solvent', metadata.solvent, 'reference', metadata.reference, ...
        'seqfil', 'EPSIProjection', ...
        'overwrite', true);
    info.projectionLength = numel(projection);
    info.sourceDisplay = displayName;
    info.reconstruction = reconstruction;
end
