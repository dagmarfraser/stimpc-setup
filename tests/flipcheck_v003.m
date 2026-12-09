% flipcheck_v003.m - quick PTB timing check on the mirrored PROPixx (8 Dec 2026)
% Opens a fullscreen window on the highest screen, measures the flip interval,
% then flips 1200 frames (10 s at 120 Hz, black/white alternating) and counts
% deadline misses. Results are printed as FLIPCHECK lines for the caller's log.
% v002: graceful exit. Any error (or Escape during the loops) closes the PTB
% window and returns to the desktop, then reports the error.
% v003: sets the projector mode and switches the console off itself, and puts both
% back at the end, also after an error or Escape (stimpc_projector).
KbName('UnifyKeyNames');
stimpc_projector('120');
try
    Screen('Preference', 'Verbosity', 4);
    AssertOpenGL;
    scr = max(Screen('Screens'));
    [w, rect] = Screen('OpenWindow', scr, 0);
    [ifi, nvalid, sd] = Screen('GetFlipInterval', w, 200, 0.0001, 10);
    fprintf('FLIPCHECK ifi=%.6f ms (%.3f Hz), samples=%d, sd=%.6f ms, rect=%dx%d\n', ...
        ifi*1000, 1/ifi, nvalid, sd*1000, rect(3), rect(4));
    n = 1200;
    t = zeros(n, 1);
    missed = zeros(n, 1);
    vbl = Screen('Flip', w);
    for i = 1:n
        [~, ~, keyCode] = KbCheck; if keyCode(KbName('ESCAPE')), error('stimpc:abort', 'Aborted with Escape.'); end
        Screen('FillRect', w, 255*mod(i, 2));
        [vbl, ~, ~, missed(i)] = Screen('Flip', w, vbl + 0.5*ifi);
        t(i) = vbl;
    end
    d = diff(t)*1000;
    fprintf('FLIPCHECK frames=%d mean=%.4f ms sd=%.4f ms min=%.4f max=%.4f missed=%d gaps>1.5ifi=%d\n', ...
        n, mean(d), std(d), min(d), max(d), sum(missed > 0), sum(d > 1.5*ifi*1000));
    sca;
    stimpc_projector('done');
catch err
    sca;                 % close PTB windows, restore the desktop
    ShowCursor; Priority(0);
    stimpc_projector('done');
    if strcmp(err.identifier, 'stimpc:abort'), disp(err.message); else, rethrow(err); end
end
