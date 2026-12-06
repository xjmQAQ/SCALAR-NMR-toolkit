function paths = exportEPSIResults(result, outputDir, inputFidFolder, displayName, timeData2D, options)
%EXPORTEPSIRESULTS Export the currently displayed 2D EPSI result as time-domain fid.

    arguments
        result struct
        outputDir (1,:) char
        inputFidFolder (1,:) char
        displayName (1,:) char
        timeData2D {mustBeNumeric}
        options.ProjectRoot (1,:) char = fileparts(fileparts(mfilename('fullpath')))
        options.Sw1 (1,1) double = 8012.82051282
        options.Fn1 double = []
    end

    if ~exist(outputDir, 'dir')
        mkdir(outputDir);
    end

    [~, inputName] = fileparts(inputFidFolder);
    baseName = regexprep(inputName, '[^\w\-]+', '_');
    template2D = fullfile(options.ProjectRoot, 'reference data', '2D', 'COSY-serum.fid');
    sw1 = options.Sw1;
    displayKey = displayNameToKey(displayName);
    fn1 = options.Fn1;
    if isempty(fn1)
        fn1 = result.params.fn1;
    end

    paths = struct();
    paths.outputDir = outputDir;
    paths.current2D = writeVarianFID(fullfile(outputDir, ...
        sprintf('%s_block%d_%s_2D.fid', baseName, result.params.block, displayKey)), ...
        timeData2D, ...
        'dimension', '2d', ...
        'fn', result.params.fn2, ...
        'fn1', fn1, ...
        'sw', result.swF2, ...
        'sw1', sw1, ...
        'procparTemplate', template2D, ...
        'overwrite', true);
    paths.current2D.validation = validateVarianFID(paths.current2D.outputFidFolder, paths.current2D);

    save(fullfile(outputDir, [baseName '_processed_workspace.mat']), 'result', 'paths');
end

function key = displayNameToKey(displayName)
    switch strtrim(displayName)
        case '+Ga'
            key = 'plusGa';
        case '-Ga'
            key = 'minusGa';
        case '+Ga + -Ga'
            key = 'sumGa';
        otherwise
            key = regexprep(displayName, '[^\w\-]+', '_');
            key = regexprep(key, '_+', '_');
            key = regexprep(key, '^_|_$', '');
            if isempty(key)
                key = 'current';
            end
    end
end
