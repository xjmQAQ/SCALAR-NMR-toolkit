function report = validateVarianFID(fidFolder, expected)
%VALIDATEVARIANFID Check Varian fid header/procpar consistency.
%
% report = validateVarianFID(fidFolder)
% report = validateVarianFID(fidFolder, expected)
%
% This is a lightweight export sanity check for datasets written by
% writeVarianFID.  It verifies the binary file header, file size, and the
% procpar fields that MestReNova commonly uses to identify 2D dimensions.

    if nargin < 2
        expected = struct();
    end

    report = struct();
    report.fidFolder = char(fidFolder);
    report.ok = true;
    report.messages = {};

    fidPath = fullfile(report.fidFolder, 'fid');
    procparPath = fullfile(report.fidFolder, 'procpar');
    if ~exist(fidPath, 'file')
        report = addIssue(report, sprintf('Missing fid file: %s', fidPath));
        return;
    end
    if ~exist(procparPath, 'file')
        report = addIssue(report, sprintf('Missing procpar file: %s', procparPath));
        return;
    end

    header = readFidHeader(fidPath);
    procpar = readProcparNumbers(procparPath, {'np','fn','fn1','ni','arraydim','celem','sw','sw1'});

    report.header = header;
    report.procpar = procpar;

    expectedBytes = 32 + double(header.nblocks) * double(header.bbytes);
    fidInfo = dir(fidPath);
    report.bytesExpected = expectedBytes;
    report.bytesFound = fidInfo.bytes;
    report = checkEqual(report, 'fid byte size', fidInfo.bytes, expectedBytes, 0);

    report = checkEqual(report, 'procpar np vs fid header np', getField(procpar, 'np'), header.np, 0);
    report = checkEqual(report, 'procpar arraydim vs fid nblocks', getField(procpar, 'arraydim'), header.nblocks, 0);
    report = checkEqual(report, 'procpar ni vs fid nblocks', getField(procpar, 'ni'), header.nblocks, 0);
    report = checkEqual(report, 'procpar celem vs fid nblocks', getField(procpar, 'celem'), header.nblocks, 0);

    names = {'np','fn','fn1','ni','arraydim','sw','sw1'};
    for k = 1:numel(names)
        name = names{k};
        if isfield(expected, name)
            tol = 0;
            if strncmp(name, 'sw', 2)
                tol = max(1e-9, abs(double(expected.(name))) * 1e-9);
            end
            report = checkEqual(report, ['expected ' name], getField(procpar, name), expected.(name), tol);
        end
    end

    if report.ok
        report.messages = {'Varian fid validation passed.'};
    end
end

function header = readFidHeader(fidPath)
    fid = fopen(fidPath, 'r', 'ieee-be');
    if fid < 0
        error('Cannot open fid file: %s', fidPath);
    end
    cleanup = onCleanup(@() fclose(fid));
    header.nblocks = fread(fid, 1, 'int32');
    header.ntraces = fread(fid, 1, 'int32');
    header.np = fread(fid, 1, 'int32');
    header.ebytes = fread(fid, 1, 'int32');
    header.tbytes = fread(fid, 1, 'int32');
    header.bbytes = fread(fid, 1, 'int32');
    header.vers_id = fread(fid, 1, 'int16');
    header.status = fread(fid, 1, 'int16');
    header.nbheaders = fread(fid, 1, 'int32');
end

function values = readProcparNumbers(procparPath, names)
    txt = fileread(procparPath);
    lines = regexp(txt, '\r\n|\n|\r', 'split');
    values = struct();
    for k = 1:numel(names)
        name = names{k};
        idx = findProcparHeader(lines, name);
        if isempty(idx) || idx + 1 > numel(lines)
            continue;
        end
        nums = sscanf(lines{idx + 1}, '%f');
        if numel(nums) >= 2
            values.(name) = nums(2);
        end
    end
end

function idx = findProcparHeader(lines, name)
    idx = [];
    expr = ['^' regexptranslate('escape', name) '\s'];
    for i = 1:numel(lines)
        if ~isempty(regexp(lines{i}, expr, 'once'))
            idx = i;
            return;
        end
    end
end

function value = getField(data, name)
    if isfield(data, name)
        value = data.(name);
    else
        value = NaN;
    end
end

function report = checkEqual(report, label, found, expected, tolerance)
    if isnan(found)
        report = addIssue(report, sprintf('%s missing; expected %.15g.', label, double(expected)));
        return;
    end
    if abs(double(found) - double(expected)) > tolerance
        report = addIssue(report, sprintf('%s mismatch: found %.15g, expected %.15g.', ...
            label, double(found), double(expected)));
    end
end

function report = addIssue(report, message)
    report.ok = false;
    report.messages{end + 1} = message;
end
