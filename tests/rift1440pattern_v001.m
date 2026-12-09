% rift1440pattern_v001.m - static 1440 Hz packing pattern for vputil vline check (9 Dec 2026)
% Fills sub-frame k (k = 0..11) with grey level 16*(k+1) and holds the packed
% composite on the PROPixx for holdSecs, so `vline` in vputil can read the pixels
% the projector receives. PsychProPixx packs sub-frame k into quadrant mod(k,4)
% (TL, TR, BL, BR) and colour channel floor(k/4) (R, G, B). Expected composite:
%   TL R16 G80 B144 | TR R32 G96 B160 | BL R48 G112 B176 | BR R64 G128 B192
holdSecs = 40;
PsychDefaultSetup(2);
scr = max(Screen('Screens'));
w = PsychImaging('OpenWindow', scr, 0);
PsychProPixx('SetupFastDisplayMode', w, 12, 2);
img = PsychProPixx('GetImageBuffer');
levels = 16 * (1:12);
fprintf('PATTERN levels(k=0..11)=%s\n', mat2str(levels));
tEnd = GetSecs + holdSecs;
nComp = 0;
while GetSecs < tEnd
    for k = 0:11
        Screen('FillRect', img, levels(k+1) / 255);
        PsychProPixx('QueueImage', img);
    end
    nComp = nComp + 1;
end
PsychProPixx('DisableFastDisplayMode');
sca;
fprintf('PATTERN composites=%d over %d s\n', nComp, holdSecs);
