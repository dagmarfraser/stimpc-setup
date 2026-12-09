% rift480check_v003.m - PROPixx RGB Quad 480 Hz check (9 Dec 2026)
% Sets the PROPixx to [2] RGB Quad 480Hz itself (via vputil, no Datapixx
% calls, so vpixx-device-server can stay running).
% Part A: 10 s of colour sub-frames cycling red, green, blue, white at 480 Hz;
%         reports composite (120 Hz) frame timing.
% Part B: a static packed frame with four known colours, read back from the
%         framebuffer (what the GPU sends), then held for holdSecs to look at.
%         PsychProPixx puts sub-frame k in quadrant k+1: TL, TR, BL, BR.
% v002: graceful exit. Any error (or Escape during the loops) closes the PTB
% window and returns to the desktop, then reports the error.
% v003: sets the projector mode and switches the console off itself, and puts both
% back at the end, also after an error or Escape (stimpc_projector).
KbName('UnifyKeyNames');
stimpc_projector('480');
try
    holdSecs = 20;
    cols = [255 0 0; 0 255 0; 0 0 255; 64 128 192];   % sub-frames 0..3 for part B
    PsychDefaultSetup(2);
    scr = max(Screen('Screens'));
    w = PsychImaging('OpenWindow', scr, 0);
    ifi = Screen('GetFlipInterval', w);
    [W, H] = Screen('WindowSize', w);
    fprintf('RIFT480 ifi=%.6f ms (%.3f Hz)\n', ifi*1000, 1/ifi);

    % Part A: timing
    PsychProPixx('SetupFastDisplayMode', w, 4, 2);
    img = PsychProPixx('GetImageBuffer');
    cyc = [1 0 0; 0 1 0; 0 0 1; 1 1 1];
    nSub = 10 * 480;
    for k = 0:nSub-1
        if mod(k, 4) == 0  % check Escape once per 120 Hz frame
            [~, ~, keyCode] = KbCheck; if keyCode(KbName('ESCAPE')), error('stimpc:abort', 'Aborted with Escape.'); end
        end
        Screen('FillRect', img, cyc(mod(k, 4) + 1, :));
        PsychProPixx('QueueImage', img);
    end
    t = PsychProPixx('GetTimingSamples');
    PsychProPixx('DisableFastDisplayMode');
    d = diff(t(:))*1000;
    fprintf('RIFT480 composites=%d (expected %d) mean=%.4f ms sd=%.4f ms max=%.4f ms gaps>1.5ifi=%d\n', ...
        numel(t), nSub/4, mean(d), std(d), max(d), sum(d > 1.5*ifi*1000));

    % Part B: packed colour readback, flipmethod 0 so the front buffer is current
    PsychProPixx('SetupFastDisplayMode', w, 4, 0);
    img = PsychProPixx('GetImageBuffer');
    for k = 0:3
        Screen('FillRect', img, cols(k+1, :) / 255);
        PsychProPixx('QueueImage', img);
    end
    fb = Screen('GetImage', w, [], 'frontBuffer');
    names = {'TL', 'TR', 'BL', 'BR'};
    pts = [W/4 H/4; 3*W/4 H/4; W/4 3*H/4; 3*W/4 3*H/4];
    for q = 1:4
        px = squeeze(fb(round(pts(q,2)), round(pts(q,1)), :))';
        fprintf('RIFT480 quadrant %s expected %s read %s %s\n', names{q}, mat2str(cols(q,:)), ...
            mat2str(double(px)), ifelse_ok(isequal(double(px), cols(q,:))));
    end
    tEnd = GetSecs + holdSecs;
    while GetSecs < tEnd
        [~, ~, keyCode] = KbCheck; if keyCode(KbName('ESCAPE')), error('stimpc:abort', 'Aborted with Escape.'); end
        for k = 0:3
            Screen('FillRect', img, cols(k+1, :) / 255);
            PsychProPixx('QueueImage', img);
        end
    end
    PsychProPixx('DisableFastDisplayMode');
    sca;
    stimpc_projector('done');
catch err
    try, PsychProPixx('DisableFastDisplayMode'); catch, end
    sca;                 % close PTB windows, restore the desktop
    ShowCursor; Priority(0);
    stimpc_projector('done');
    if strcmp(err.identifier, 'stimpc:abort'), disp(err.message); else, rethrow(err); end
end

function s = ifelse_ok(tf)
if tf, s = 'OK'; else, s = 'MISMATCH'; end
end
