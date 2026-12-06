function params = defaultEPSIParams()
%DEFAULTEPSIPARAMS Conservative EPSI processing defaults without filename parsing.
%
% In this code, np1 is the full readout window length. The actual acquired
% EPSI sampling points are np1/2.

    params = struct();
    params.np1 = 150;
    params.np2 = 256;
    params.fn1 = 5 * round((params.np1 / 2) / 5);
    params.fn2 = 1024;
    params.step = 151;
    params.Ta = 400e-6;
    params.receiverDelay = 0;
    params.gradientDeadTime = 0;
    params.block = 1;
    params.plusOffset = 0;
    params.minusOffset = 0;
    params.sumPlusShift = 0;
    params.sumPhaseCorrect = true;
    params.autoShearAlign = true;
    params.spectrumMode = 'magnitude';
    params.autoPhase = true;
    params.phase0Degrees = 0;
    params.phase1F1Degrees = 0;
    params.phase1F2Degrees = 0;
end
