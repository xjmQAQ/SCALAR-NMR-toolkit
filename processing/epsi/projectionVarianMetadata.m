function metadata = projectionVarianMetadata(inputFidFolder, swF2)
%PROJECTIONVARIANMETADATA Preserve the acquired carrier when replacing SW.
    arguments
        inputFidFolder (1,:) char
        swF2 (1,1) double {mustBeFinite, mustBePositive}
    end
    metadata = struct('sfrq', 500, 'tn', 'H1', 'solvent', '', ...
        'reference', struct('rp', 0, 'lp', 0, 'fpmult', 1));
    procparPath = fullfile(inputFidFolder, 'procpar');
    if exist(procparPath, 'file') ~= 2
        return;
    end
    lines = regexp(fileread(procparPath), '\r\n|\n|\r', 'split');
    values = struct();
    names = {'sfrq', 'sw', 'rfl', 'rfp', 'tof', 'reffrq', 'refpos'};
    for index = 1:numel(names)
        token = parameterTokens(lines, names{index});
        if numel(token) >= 2
            value = str2double(token{2});
            if isfinite(value)
                values.(names{index}) = value;
            end
        end
    end
    if isfield(values, 'sfrq') && values.sfrq > 0
        metadata.sfrq = values.sfrq;
    end
    for name = {'tn', 'solvent'}
        token = parameterTokens(lines, name{1});
        if numel(token) >= 2
            metadata.(name{1}) = erase(token{2}, '"');
        end
    end
    if all(isfield(values, {'sw', 'rfl', 'rfp'}))
        carrierHz = values.sw / 2 - values.rfl + values.rfp;
        metadata.reference.rfl = swF2 / 2 - carrierHz + values.rfp;
        metadata.reference.rfp = values.rfp;
        metadata.carrierHz = carrierHz;
    end
    for name = {'tof', 'reffrq', 'refpos'}
        if isfield(values, name{1})
            metadata.reference.(name{1}) = values.(name{1});
        end
    end
end

function tokens = parameterTokens(lines, name)
    tokens = {};
    header = find(startsWith(lines, [name ' ']), 1);
    if ~isempty(header) && header < numel(lines)
        tokens = regexp(strtrim(lines{header + 1}), '"[^"]*"|\S+', 'match');
    end
end
