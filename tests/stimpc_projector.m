function stimpc_projector(mode)
% stimpc_projector(mode) - set up chbh-st-mri-l01 for a PTB run, or put it back.
%   stimpc_projector('480')   PROPixx RGB Quad 480Hz, console off
%   stimpc_projector('1440')  PROPixx GREY Quad 1440Hz, console off
%   stimpc_projector('120')   PROPixx normal RGB 120Hz, console off
%   stimpc_projector('done')  PROPixx normal RGB 120Hz, console back on (mirrored, 60 Hz)
% Call it before opening any PTB window, and 'done' at the end and in your catch
% block (after sca). It reloads PTB's Screen so PTB sees the new display layout.
% The sequencer is set via vputil (propixx-mode), so the VPixx device server stays on.
% 9 Dec 2026.
mode = lower(char(mode));
% Output names as saved by setup.sh's display stage; defaults are chbh-st-mri-l01's.
con = 'DisplayPort-0'; ppx = 'DisplayPort-3'; conRate = '60';
cfg = '/var/lib/stimpc-setup/propixx';
if exist(cfg, 'file')
    txt = fileread(cfg);
    v = regexp(txt, 'CONSOLE_OUTPUT=(\S*)', 'tokens', 'once'); if ~isempty(v), con = v{1}; end
    v = regexp(txt, 'PROPIXX_OUTPUT=(\S*)', 'tokens', 'once'); if ~isempty(v), ppx = v{1}; end
    v = regexp(txt, 'CONSOLE_RATE=(\S*)', 'tokens', 'once'); if ~isempty(v), conRate = v{1}; end
end
switch mode
    case {'120', '480', '1440'}
        seqMode = mode;
        xr = ['xrandr --output ' con ' --off'];
    case 'done'
        seqMode = '120';
        xr = ['xrandr --output ' con ' --mode 1920x1080 --rate ' conRate ' --same-as ' ppx];
    otherwise
        error('stimpc_projector: mode must be ''120'', ''480'', ''1440'' or ''done''.');
end
env = 'LD_LIBRARY_PATH= ';   % keep MATLAB's own libraries away from vputil and xrandr
[st, out] = system([env 'propixx-mode ' seqMode]);
fprintf('%s', out);
if st ~= 0
    warning('stimpc_projector: projector mode %s not confirmed.', seqMode);
end
if isempty(con)
    st = 0; out = '';   % no console configured
else
    [st, out] = system([env xr]);
end
if st ~= 0
    warning('stimpc_projector: xrandr failed: %s', out);
end
pause(2);       % let the X server and GNOME settle
clear Screen    % PTB reads the display layout when Screen loads
if strcmp(mode, 'done'), consoleState = 'on'; else, consoleState = 'off'; end
fprintf('STIMPC %s: projector %s Hz, console %s\n', mode, seqMode, consoleState);
end
