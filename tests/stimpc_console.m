function stimpc_console(state)
% stimpc_console('off' | 'on') - switch the console monitor output (DisplayPort-0)
% off or back to 60 Hz mirroring of the PROPixx (DisplayPort-3), then reload
% PTB's Screen so it sees the new layout. PTB only page-flips cleanly with the
% console off (chbh-st-mri-l01, 9 Dec 2026).
switch lower(state)
    case 'off'
        cmd = 'xrandr --output DisplayPort-0 --off';
    case 'on'
        cmd = 'xrandr --output DisplayPort-0 --mode 1920x1080 --rate 60 --same-as DisplayPort-3';
    otherwise
        error('stimpc_console: state must be ''off'' or ''on''.');
end
[status, out] = system(cmd);
if status ~= 0
    warning('stimpc_console: xrandr failed: %s', out);
end
pause(2);           % let the X server and GNOME settle
clear Screen        % PTB reads the display layout when Screen loads
fprintf('STIMPC console %s\n', lower(state));
end
