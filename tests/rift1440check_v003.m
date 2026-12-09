% rift1440check_v003.m - PROPixx GREY Quad 1440 Hz check for RIFT (9 Dec 2026)
% Sets the PROPixx to [5] GREY Quad 1440Hz itself (via vputil, no Datapixx
% calls, so vpixx-device-server can stay running). Draws a 1440 Hz sinusoidal flicker (60 Hz tag) in a
% central disc for 10 s via PsychProPixx and reports composite-frame timing.
% v002: graceful exit. Any error (or Escape during the loops) closes the PTB
% window and returns to the desktop, then reports the error.
% v003: sets the projector mode and switches the console off itself, and puts both
% back at the end, also after an error or Escape (stimpc_projector).
KbName('UnifyKeyNames');
stimpc_projector('1440');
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
        if mod(k, 12) == 0  % check Escape once per 120 Hz frame
            [~, ~, keyCode] = KbCheck; if keyCode(KbName('ESCAPE')), error('stimpc:abort', 'Aborted with Escape.'); end
        end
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
    stimpc_projector('done');
catch err
    try, PsychProPixx('DisableFastDisplayMode'); catch, end
    sca;                 % close PTB windows, restore the desktop
    ShowCursor; Priority(0);
    stimpc_projector('done');
    if strcmp(err.identifier, 'stimpc:abort'), disp(err.message); else, rethrow(err); end
end
