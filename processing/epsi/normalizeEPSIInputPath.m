function inputFolder = normalizeEPSIInputPath(droppedNames)
%NORMALIZEEPSIINPUTPATH Resolve dropped files/folders to one Varian dataset.

    if ischar(droppedNames) || (isstring(droppedNames) && isscalar(droppedNames))
        droppedNames = cellstr(droppedNames);
    elseif isstring(droppedNames)
        droppedNames = cellstr(droppedNames(:));
    end
    if ~iscell(droppedNames) || isempty(droppedNames)
        error('Drop a Varian .fid folder, its fid/procpar file, or a parent folder.');
    end

    candidates = {};
    for index = 1:numel(droppedNames)
        pathName = strtrim(char(droppedNames{index}));
        pathName = stripSurroundingQuotes(pathName);
        if isempty(pathName)
            continue;
        end

        if exist(pathName, 'file') == 2
            [parentFolder, fileName, extension] = fileparts(pathName);
            leafName = lower([fileName extension]);
            if ismember(leafName, {'fid', 'procpar'}) && isVarianFolder(parentFolder)
                candidates{end + 1} = parentFolder; %#ok<AGROW>
            end
            continue;
        end

        if exist(pathName, 'dir') ~= 7
            continue;
        end
        if isVarianFolder(pathName)
            candidates{end + 1} = pathName; %#ok<AGROW>
            continue;
        end

        children = dir(fullfile(pathName, '*.fid'));
        children = children([children.isdir]);
        for childIndex = 1:numel(children)
            childFolder = fullfile(children(childIndex).folder, children(childIndex).name);
            if isVarianFolder(childFolder)
                candidates{end + 1} = childFolder; %#ok<AGROW>
            end
        end
    end

    candidates = uniquePaths(candidates);
    if isempty(candidates)
        error(['No Varian dataset was found. Drop a .fid folder, the fid or ' ...
            'procpar file inside it, or a parent containing exactly one .fid folder.']);
    end
    if numel(candidates) > 1
        preview = strjoin(candidates(1:min(4, numel(candidates))), newline);
        error('More than one Varian dataset was found:%s%s', newline, preview);
    end
    inputFolder = candidates{1};
end

function tf = isVarianFolder(pathName)
    tf = exist(pathName, 'dir') == 7 && ...
        exist(fullfile(pathName, 'fid'), 'file') == 2;
end

function out = stripSurroundingQuotes(in)
    out = in;
    if numel(out) >= 2 && ((out(1) == '"' && out(end) == '"') || ...
            (out(1) == '''' && out(end) == ''''))
        out = out(2:end - 1);
    end
end

function paths = uniquePaths(paths)
    if isempty(paths)
        return;
    end
    normalized = cellfun(@(pathName) lower(strrep(pathName, '/', '\')), ...
        paths, 'UniformOutput', false);
    [~, firstIndices] = unique(normalized, 'stable');
    paths = paths(sort(firstIndices));
end
