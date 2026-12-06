function presets = loadEPSIPresets20260725()
%LOADEPSIPRESETS20260725 Recommended no-window EPSI parameters for recent data.
%
% These presets come from targeted scans of the 20260725 exp datasets. They
% are intended as convenient starting points for GUI loading and further
% local optimization, not as hard-coded processing rules.

    rows = {
        'EPSICOSY-inhomo-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.04-nt32-z1-2000.fid',  1, 150, 256, 151, 200, 1024, 20,  0.25, 136.1462, 0.3872, 0.3777, 12.0000,  16.6667, 2, 6
        'EPSICOSY-inhomo-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.03-nt32-z1-500.fid',   1, 150, 256, 151, 200, 1024, 20, -3.00, 135.6513, 0.2298, 0.2191, 12.6667,  31.5000, 3, 6
        'EPSICOSY-inhomo-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.03-nt32-z1-2000.fid',  1, 150, 256, 151, 200, 1024, 22, -1.25, 133.7129, 0.2036, 0.2025, 13.5000,  14.8333, 2, 6
        'EPSICOSY-inhomo-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.04-nt32-z1-500.fid',   1, 150, 256, 151, 150, 1024, 18, -2.00, 132.9238, 0.2904, 0.2569, 26.5000,  20.8000, 2, 5
        'EPSICOSY-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.03-nt32.fid',                 1, 150, 256, 151, 150, 1024, 16,  1.00, 132.0516, 0.1695, 0.1806, 42.7500,  28.8333, 4, 6
        'EPSICOSY-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.04-nt32.fid',                 1, 150, 256, 151, 150, 1024, 16,  0.75, 127.5486, 0.2809, 0.2733, 45.2500,  25.8333, 4, 6
        'EPSI-np1-150-np2-256-bandwidth20-Ge100-150-nt32.fid',                              1, 150, 256, 151, 150, 1024, 18, -3.00, 125.7786, 0.0728, 0.0802, 37.0000,  30.0000, 4, 6
        'EPSI-np1-150-np2-256-Ge100-120-150-nt8.fid',                                       1, 150, 256, 151, 150, 1024, 18, -2.25, 122.4097, 0.1287, 0.1223, 37.0000,  38.6667, 4, 6
        'EPSI-inhomo-np1-150-np2-256-bandwidth20-Ge100-150-nt32-z1-1500.fid',               1, 150, 256, 151, 200, 1024, 18, -2.00, 119.3358, 0.0738, 0.0769, 15.0000,  27.8000, 2, 5
        'EPSICOSY-inhomo-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.04-nt128-z1-1500.fid', 1, 150, 256, 151, 200, 1024, 20,  0.50, 119.2004, 0.0302, 0.0364,  8.5000,  35.8333, 2, 6
        'EPSI-np1-150-np2-256-bandwidth10-Ge60-100-120-150-nt8.fid',                        1, 150, 256, 151, 200, 1024, 16,  0.00, 112.7322, 0.5429, 0.5873, 15.0000,  21.5000, 2, 4
        'EPSI-np1-100-np2-256-Ge60-100-150-200-300-nt8.fid',                                1, 150, 256, 151, 150, 1024, 20, -2.75,  83.4783, 0.1158, 0.1136, 31.1667, 115.5000, 6, 6
        'EPSICOSY-inhomo-np1-150-np2-256-bandwidth20-Ge100-150-mixT0.03-nt128-z1-1500.fid', 1, 150, 256, 151, 200, 1024, 20,  0.50,  73.1073, 0.0296, 0.0352, 34.6667,  35.3333, 3, 6
    };

    empty = struct('inputName', '', 'block', [], 'np1', [], 'np2', [], ...
        'step', [], 'fn1', [], 'fn2', [], 'plusOffset', [], ...
        'sumPlusShift', [], 'score', [], 'tailRatio', [], ...
        'plusTailRatio', [], 'f1Fwhm', [], 'f2Fwhm', [], ...
        'f1PeakCount', [], 'f2PeakCount', []);
    presets = repmat(empty, size(rows, 1), 1);

    for k = 1:size(rows, 1)
        presets(k).inputName = rows{k, 1};
        presets(k).block = rows{k, 2};
        presets(k).np1 = rows{k, 3};
        presets(k).np2 = rows{k, 4};
        presets(k).step = rows{k, 5};
        presets(k).fn1 = rows{k, 6};
        presets(k).fn2 = rows{k, 7};
        presets(k).plusOffset = rows{k, 8};
        presets(k).sumPlusShift = rows{k, 9};
        presets(k).score = rows{k, 10};
        presets(k).tailRatio = rows{k, 11};
        presets(k).plusTailRatio = rows{k, 12};
        presets(k).f1Fwhm = rows{k, 13};
        presets(k).f2Fwhm = rows{k, 14};
        presets(k).f1PeakCount = rows{k, 15};
        presets(k).f2PeakCount = rows{k, 16};
    end
end
