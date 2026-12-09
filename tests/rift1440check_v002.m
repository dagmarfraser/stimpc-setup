% rift1440check_v002.m - PROPixx GREY Quad 1440 Hz check for RIFT (9 Dec 2026)
% Assumes the PROPixx sequencer was set to [5] GREY Quad 1440Hz in vputil
% ("seq", then 5), so no Datapixx calls are needed and vpixx-device-server
% can stay running. Draws a 1440 Hz sinusoidal flicker (60 Hz tag) in a
% central disc for 10 s via PsychProPixx and reports composite-frame timing.
% v002: switches the console monitor off itself (stimpc_console) and back on
% at the end, also after an error, so it runs from the MATLAB desktop as is.
stimpc_console('off');
try
    Screen('Preference', 'Verbosity', 3);
    AssertOpenGL;
    PsychDefaultSetup(2);
    scr = max(Screen('Screens'));
    w = PsychImaging('OpenWindow', scr, 0);
    ifi = Screen('GetFlipInterval', w);
    fprintf('RIFTCHECK ifi=%.6f ms (%.3f Hz)\n', ifi*1000, 1/ifi);
    PsychProPixx('SetupFastDisplayMode', w, 12, 2);   % 12 x 120 Hz = 1440 Hz, Linux flipmethod 2
    img = PsychProPixx('GetImageBuffer');
    [iw, ih] = Screen('WindowSize', img);
    fprintf('RIFTCHECK subimage=%dx%d\n', iw, ih);
    fTag = 60;                       % tagging frequency, Hz
    fs = 1440;                       % sub-frame rate
    nSub = 10 * fs;                  % 10 s
    disc = CenterRectOnPoint([0 0 200 200], iw/2, ih/2);
    for k = 0:nSub-1
        lum = 0.5 + 0.5*sin(2*pi*fTag*k/fs);
        Screen('FillRect', img, 0);
        Screen('FillOval', img, lum, disc);
        PsychProPixx('QueueImage', img);
    end
    t = PsychProPixx('GetTimingSamples');
    PsychProPixx('DisableFastDisplayMode');
    sca;
    d = diff(t(:))*1000;
    fprintf('RIFTCHECK composites=%d (expected %d) mean=%.4f ms sd=%.4f ms max=%.4f ms gaps>1.5ifi=%d\n', ...
        numel(t), nSub/12, mean(d), std(d), max(d), sum(d > 1.5*ifi*1000));
catch err
    sca;
    stimpc_console('on');
    rethrow(err);
end
stimpc_console('on');
