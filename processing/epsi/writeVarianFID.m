function info = writeVarianFID(outputFidFolder, data, varargin)
%WRITEVARIANFID Write a new Varian/Agilent .fid dataset from scratch.
%
%   info = writeVarianFID(outputFidFolder, data)
%   info = writeVarianFID(..., 'sw', 8012.8205, 'sw1', 8012.8205)
%
% DATA CONVENTION
%   vector data         -> one 1D Varian block
%   matrix data [M x N] -> M Varian blocks, one complex trace per block
%
% The binary fid file is written big-endian, float32, real/imag interleaved,
% matching the reference files in this workspace (status = 201).
%
% If you want a full instrument-style procpar, pass a reference procpar with:
%   'procparTemplate', 'reference data/2D/COSY-serum.fid/procpar'
% The fid binary is still written from scratch; only the text procpar metadata
% are copied and updated.

    p = inputParser;
    p.addRequired('outputFidFolder', @(x)ischar(x) || isstring(x));
    p.addRequired('data', @(x)isnumeric(x) && ~isempty(x) && (isvector(x) || ismatrix(x)));
    p.addParameter('dimension', 'auto', @(x)ischar(x) || isstring(x));
    p.addParameter('sw', [], @(x)isnumeric(x) && isscalar(x) && x > 0);
    p.addParameter('sw1', [], @(x)isnumeric(x) && isscalar(x) && x > 0);
    p.addParameter('fn', [], @(x)isnumeric(x) && isscalar(x) && x > 0);
    p.addParameter('fn1', [], @(x)isnumeric(x) && isscalar(x) && x > 0);
    p.addParameter('ni', [], @(x)isnumeric(x) && isscalar(x) && x >= 0);
    p.addParameter('arraydim', [], @(x)isnumeric(x) && isscalar(x) && x >= 1);
    p.addParameter('ctcount', 1, @(x)isnumeric(x) && isscalar(x) && x >= 0);
    p.addParameter('sfrq', 500, @(x)isnumeric(x) && isscalar(x) && x > 0);
    p.addParameter('dfrq', 125, @(x)isnumeric(x) && isscalar(x) && x > 0);
    p.addParameter('tn', 'H1', @(x)ischar(x) || isstring(x));
    p.addParameter('solvent', 'd2o', @(x)ischar(x) || isstring(x));
    p.addParameter('seqfil', '', @(x)ischar(x) || isstring(x));
    p.addParameter('apptype', '', @(x)ischar(x) || isstring(x));
    p.addParameter('procparTemplate', '', @(x)ischar(x) || isstring(x));
    p.addParameter('status', 201, @(x)isnumeric(x) && isscalar(x));
    p.addParameter('reference', struct(), @isstruct);
    p.addParameter('overwrite', false, @(x)islogical(x) || isnumeric(x));
    p.addParameter('verbose', true, @(x)islogical(x) || isnumeric(x));
    p.parse(outputFidFolder, data, varargin{:});
    referenceNames = fieldnames(p.Results.reference);
    allowedReference = {'rfl', 'rfp', 'tof', 'reffrq', 'refpos', 'rp', 'lp', 'fpmult'};
    for referenceIndex = 1:numel(referenceNames)
        name = referenceNames{referenceIndex};
        value = p.Results.reference.(name);
        if ~ismember(name, allowedReference) || ...
                ~isnumeric(value) || ~isscalar(value) || ~isfinite(value)
            error('Invalid numeric reference parameter: %s', name);
        end
    end

    outputFidFolder = char(p.Results.outputFidFolder);
    dimension = lower(char(p.Results.dimension));
    overwrite = logical(p.Results.overwrite);
    verbose = logical(p.Results.verbose);

    if ~ismember(dimension, {'auto','1d','2d'})
        error('dimension must be ''auto'', ''1d'', or ''2d''.');
    end

    data = double(data);
    if any(~isfinite(real(data(:)))) || any(~isfinite(imag(data(:))))
        error('data contains NaN or Inf values.');
    end

    if isvector(data)
        data = reshape(data, 1, []);
        is2D = strcmp(dimension, '2d');
    else
        is2D = ~strcmp(dimension, '1d');
    end

    nblocks = size(data, 1);
    ntraces = 1;
    nComplex = size(data, 2);
    np = 2 * nComplex;
    ebytes = 4;
    tbytes = np * ebytes;
    nbheaders = 1;
    bbytes = tbytes + 28 * nbheaders;
    status = int16(p.Results.status);
    vers_id = int16(0);

    if exist(outputFidFolder, 'dir')
        if overwrite
            rmdir(outputFidFolder, 's');
        else
            error('Output folder exists. Use ''overwrite'', true to replace it: %s', outputFidFolder);
        end
    end
    mkdir(outputFidFolder);

    fidPath = fullfile(outputFidFolder, 'fid');
    fid = fopen(fidPath, 'w', 'ieee-be');
    if fid < 0
        error('Cannot create fid file: %s', fidPath);
    end

    try
        fwrite(fid, int32(nblocks), 'int32');
        fwrite(fid, int32(ntraces), 'int32');
        fwrite(fid, int32(np), 'int32');
        fwrite(fid, int32(ebytes), 'int32');
        fwrite(fid, int32(tbytes), 'int32');
        fwrite(fid, int32(bbytes), 'int32');
        fwrite(fid, vers_id, 'int16');
        fwrite(fid, status, 'int16');
        fwrite(fid, int32(nbheaders), 'int32');

        for ib = 1:nblocks
            writeBlockHeader(fid, ib, status, p.Results.ctcount);
            z = data(ib, :).';
            interleaved = zeros(np, 1);
            interleaved(1:2:end) = real(z);
            interleaved(2:2:end) = imag(z);
            fwrite(fid, single(interleaved), 'float32');
        end
        fclose(fid);
    catch ME
        fclose(fid);
        rethrow(ME);
    end

    opts = p.Results;
    if isempty(opts.fn), opts.fn = np; end
    if isempty(opts.fn1), opts.fn1 = max(1, nblocks); end
    if isempty(opts.ni), opts.ni = double(is2D) * nblocks; end
    if isempty(opts.arraydim), opts.arraydim = nblocks; end
    if isempty(opts.sw), opts.sw = 1 / max(eps, nComplex); end
    if isempty(opts.sw1), opts.sw1 = max(1, nblocks); end
    if isempty(opts.seqfil)
        if is2D, opts.seqfil = 'EPSI2D'; else, opts.seqfil = 'EPSI1D'; end
    end
    if isempty(opts.apptype)
        if is2D, opts.apptype = 'homo2D'; else, opts.apptype = 'std1D'; end
    end

    procparPath = fullfile(outputFidFolder, 'procpar');
    if ~isempty(char(opts.procparTemplate))
        writeProcparFromTemplate(procparPath, char(opts.procparTemplate), opts, np, nblocks, is2D);
    else
        writeMinimalProcpar(procparPath, opts, np, nblocks, is2D);
    end
    writeTextFile(fullfile(outputFidFolder, 'text'), 'Created by writeVarianFID');
    writeTextFile(fullfile(outputFidFolder, 'log'), sprintf('writeVarianFID wrote %s on %s\n', fidPath, datestr(now)));

    info = struct();
    info.outputFidFolder = outputFidFolder;
    info.fidPath = fidPath;
    info.nblocks = nblocks;
    info.ntraces = ntraces;
    info.np = np;
    info.nComplex = nComplex;
    info.ebytes = ebytes;
    info.tbytes = tbytes;
    info.bbytes = bbytes;
    info.status = double(status);
    info.nbheaders = nbheaders;
    info.fn = opts.fn;
    info.fn1 = opts.fn1;
    info.sw = opts.sw;
    info.sw1 = opts.sw1;
    info.ni = opts.ni;
    info.arraydim = opts.arraydim;
    info.bytesExpected = 32 + nblocks * bbytes;
    fidInfo = dir(fidPath);
    info.bytesWritten = fidInfo.bytes;

    if verbose
        fprintf('Wrote %s\n', outputFidFolder);
        fprintf('  nblocks=%d ntraces=%d np=%d ebytes=%d status=%d bytes=%d\n', ...
            nblocks, ntraces, np, ebytes, double(status), info.bytesWritten);
    end
end

function writeBlockHeader(fid, ib, status, ctcount)
    fwrite(fid, int16(0), 'int16');
    fwrite(fid, int16(status), 'int16');
    fwrite(fid, int16(ib), 'int16');
    fwrite(fid, int16(0), 'int16');
    fwrite(fid, int32(ctcount), 'int32');
    fwrite(fid, single(0), 'float32');
    fwrite(fid, single(0), 'float32');
    fwrite(fid, single(0), 'float32');
    fwrite(fid, single(0), 'float32');
end

function writeTextFile(pathName, textValue)
    fid = fopen(pathName, 'w');
    if fid < 0, error('Cannot write %s', pathName); end
    cleanup = onCleanup(@() fclose(fid));
    fprintf(fid, '%s\n', textValue);
end

function writeMinimalProcpar(procparPath, opts, np, nblocks, is2D)
    fid = fopen(procparPath, 'w');
    if fid < 0, error('Cannot write procpar: %s', procparPath); end
    cleanup = onCleanup(@() fclose(fid));

    writeStringParam(fid, 'apptype', char(opts.apptype));
    writeNumericParam(fid, 'arraydim', opts.arraydim);
    writeStringParam(fid, 'array', '');
    writeNumericParam(fid, 'at', double(np) / (2 * opts.sw));
    writeStringParam(fid, 'date', datestr(now, 'mmm dd yyyy'));
    writeNumericParam(fid, 'dfrq', opts.dfrq);
    writeNumericParam(fid, 'fn', opts.fn);
    writeNumericParam(fid, 'fn1', opts.fn1);
    writeNumericParam(fid, 'lb', 0);
    writeNumericParam(fid, 'gf', 0);
    writeNumericParam(fid, 'gfs', 0);
    writeNumericParam(fid, 'sb', 0);
    writeNumericParam(fid, 'sbs', 0);
    writeNumericParam(fid, 'awc', 0);
    writeStringParam(fid, 'proc', 'ft');
    writeNumericParam(fid, 'ni', opts.ni);
    writeNumericParam(fid, 'np', np);
    writeStringParam(fid, 'seqfil', char(opts.seqfil));
    writeNumericParam(fid, 'sfrq', opts.sfrq);
    writeStringParam(fid, 'solvent', char(opts.solvent));
    if is2D
        writeNumericParam(fid, 'sw1', opts.sw1);
        writeNumericParam(fid, 'lb1', 0);
        writeNumericParam(fid, 'gf1', 0);
        writeNumericParam(fid, 'gfs1', 0);
        writeNumericParam(fid, 'sb1', 0);
        writeNumericParam(fid, 'sbs1', 0);
        writeNumericParam(fid, 'awc1', 0);
        writeStringParam(fid, 'proc1', 'ft');
    end
    writeNumericParam(fid, 'sw', opts.sw);
    writeStringParam(fid, 'tn', char(opts.tn));
    writeNumericParam(fid, 'nt', max(1, opts.ctcount));
    writeNumericParam(fid, 'celem', 1);
    writeNumericParam(fid, 'ct', max(1, opts.ctcount));
    writeNumericParam(fid, 'nblocks', nblocks);
    names = fieldnames(opts.reference);
    for index = 1:numel(names)
        writeNumericParam(fid, names{index}, opts.reference.(names{index}));
    end
end

function writeProcparFromTemplate(procparPath, templatePath, opts, np, nblocks, is2D)
    if exist(templatePath, 'dir')
        templatePath = fullfile(templatePath, 'procpar');
    end
    if ~exist(templatePath, 'file')
        error('procparTemplate does not exist: %s', templatePath);
    end

    txt = fileread(templatePath);
    lines = regexp(txt, '\r\n|\n|\r', 'split');
    if ~isempty(lines) && isempty(lines{end})
        lines(end) = [];
    end

    updates = struct();
    updates.arraydim = opts.arraydim;
    updates.at = double(np) / (2 * opts.sw);
    updates.dfrq = opts.dfrq;
    updates.fn = opts.fn;
    updates.fn1 = opts.fn1;
    updates.lb = 0;
    updates.gf = 0;
    updates.gfs = 0;
    updates.sb = 0;
    updates.sbs = 0;
    updates.awc = 0;
    updates.ni = opts.ni;
    updates.np = np;
    updates.sfrq = opts.sfrq;
    updates.sw = opts.sw;
    updates.nt = max(1, opts.ctcount);
    updates.celem = nblocks;
    updates.ct = max(1, opts.ctcount);
    referenceNames = fieldnames(opts.reference);
    for index = 1:numel(referenceNames)
        updates.(referenceNames{index}) = opts.reference.(referenceNames{index});
    end
    if is2D
        updates.sw1 = opts.sw1;
        updates.lb1 = 0;
        updates.gf1 = 0;
        updates.gfs1 = 0;
        updates.sb1 = 0;
        updates.sbs1 = 0;
        updates.awc1 = 0;
    end

    names = fieldnames(updates);
    for k = 1:numel(names)
        lines = replaceProcparValue(lines, names{k}, sprintf('1 %.15g ', double(updates.(names{k}))));
    end

    lines = replaceProcparValue(lines, 'apptype', sprintf('1 "%s"', escapeProcparString(char(opts.apptype))));
    lines = replaceProcparValue(lines, 'array', '1 ""');
    lines = replaceProcparValue(lines, 'date', sprintf('1 "%s"', datestr(now, 'mmm dd yyyy')));
    lines = replaceProcparValue(lines, 'seqfil', sprintf('1 "%s"', escapeProcparString(char(opts.seqfil))));
    lines = replaceProcparValue(lines, 'solvent', sprintf('1 "%s"', escapeProcparString(char(opts.solvent))));
    lines = replaceProcparValue(lines, 'tn', sprintf('1 "%s"', escapeProcparString(char(opts.tn))));
    lines = replaceProcparValue(lines, 'proc', '1 "ft"');
    if is2D
        lines = replaceProcparValue(lines, 'proc1', '1 "ft"');
    end

    fid = fopen(procparPath, 'w');
    if fid < 0, error('Cannot write procpar: %s', procparPath); end
    cleanup = onCleanup(@() fclose(fid));
    for i = 1:numel(lines)
        fprintf(fid, '%s\n', lines{i});
    end
    for index = 1:numel(referenceNames)
        if isempty(findProcparHeader(lines, referenceNames{index}))
            writeNumericParam(fid, referenceNames{index}, opts.reference.(referenceNames{index}));
        end
    end
end

function lines = replaceProcparValue(lines, name, valueLine)
    idx = findProcparHeader(lines, name);
    if isempty(idx) || idx + 1 > numel(lines)
        return;
    end
    lines{idx + 1} = valueLine;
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

function writeNumericParam(fid, name, value)
    fprintf(fid, '%s 1 1 9.99999984307e+17 -9.99999984307e+17 0 2 1 0 1 64\n', name);
    fprintf(fid, '1 %.15g \n', double(value));
    fprintf(fid, '0 \n');
end

function writeStringParam(fid, name, value)
    fprintf(fid, '%s 2 2 256 0 0 2 1 1 1 64\n', name);
    fprintf(fid, '1 "%s"\n', escapeProcparString(value));
    fprintf(fid, '0 \n');
end

function out = escapeProcparString(in)
    out = strrep(char(in), '\', '\\');
    out = strrep(out, '"', '\"');
end
