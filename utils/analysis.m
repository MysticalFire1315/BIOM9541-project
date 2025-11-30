function results = getTakeoffFromGRF(T, name)
% Computes sum of two GRF columns, finds valleys before zero segments
% Returns: [time_of_valley, time_of_zero_start]

    % Extract time and compute sum of 2 columns
    time = T.time;
    sumForce = T{:,3} + T{:,12};

    % Compute derivative to detect valleys
    d = diff(sumForce);
    valleyIdx = find(d(1:end-1) < 0 & d(2:end) > 0) + 1;

    % Find zero-segment starts
    zeroIdx = find(sumForce == 0);
    if isempty(zeroIdx)
        results = [];
        return;
    end

    zeroEdges = diff(zeroIdx) > 1;          
    zeroStarts = [zeroIdx(1); zeroIdx(find(zeroEdges) + 1)];

    % For each zero segment, find the closest valley before it
    results = [];
    for k = 1:length(zeroStarts)
        zStart = zeroStarts(k);
        candidate = valleyIdx(valleyIdx < zStart);
        if ~isempty(candidate)
            valley = candidate(end);
            results = [results; time(valley), time(zStart)];
        end
    end
end

function alignedSegments = alignToDuration(segments, duration)
% Align all segments to same duration, keeping zero-time fixed
    n = size(segments,1);
    alignedSegments = zeros(n,2);

    for i = 1:n
        t_end   = segments(i,2);        
        t_start = t_end - duration;     
        alignedSegments(i,:) = [t_start, t_end];
    end
end

%% ------------------ Parameters ------------------
trialTypes = ["both", "left", "right"];
nRepeats = 3; % number of repeats per trial type

grfCols = {'left_ground_force_vy', 'right_ground_force_vy'};
angleCols = {'hip_flexion_r', 'knee_angle_r', 'hip_flexion_l', 'knee_angle_l'}; % Only hip/knee

%% ------------------ Load GRF and IK Segments ------------------
segmentsPerTrial = cell(size(trialTypes));
allSegments = [];

for i = 1:length(trialTypes)
    trialType = trialTypes(i);
    T_grf = readtable("../working/" + trialType + "/grf.mot", "FileType","text", "Delimiter","\t");
    seg = getTakeoffFromGRF(T_grf, "GRF during " + trialType + " takeoff");
    segmentsPerTrial{i} = seg;
    allSegments = [allSegments; seg];
end

% Determine global shortest duration
allDurations = allSegments(:,2) - allSegments(:,1);
globalMinDuration = min(allDurations);

%% ------------------ Align segments ------------------
alignedSegments = cell(size(trialTypes));
for i = 1:length(trialTypes)
    alignedSegments{i} = alignToDuration(segmentsPerTrial{i}, globalMinDuration);
end

%% ------------------ Extract GRF peaks ------------------
peakGRF = struct();
for i = 1:length(trialTypes)
    trialType = trialTypes(i);
    T_grf = readtable("../working/" + trialType + "/grf.mot", "FileType","text", "Delimiter","\t");
    segs = alignedSegments{i};
    
    peaks = zeros(size(segs,1), length(grfCols));
    for s = 1:size(segs,1)
        idx = T_grf.time >= segs(s,1) & T_grf.time <= segs(s,2);
        for c = 1:length(grfCols)
            peaks(s,c) = max(T_grf{idx, grfCols{c}});
        end
    end
    peakGRF.(trialType) = peaks;
end

%% ------------------ Extract Hip/Knee ROM ------------------
jointROM = struct();
for i = 1:length(trialTypes)
    trialType = trialTypes(i);
    T_ik = readtable("../working/" + trialType + "/ik.mot", "FileType","text", "Delimiter","\t");
    segs = alignedSegments{i};
    
    rom = zeros(size(segs,1), length(angleCols));
    for s = 1:size(segs,1)
        idx = T_ik.time >= segs(s,1) & T_ik.time <= segs(s,2);
        for c = 1:length(angleCols)
            angleData = T_ik{idx, angleCols{c}};
            rom(s,c) = angleData(end) - angleData(1); % ROM: takeoff - start
        end
    end
    jointROM.(trialType) = rom;
end


%% ------------------ Table 1: Peak Supporting Limb GRF (wide format) ------------------
% Compute mean ± SD per condition
leftUniMean  = mean(peakGRF.left(:,1));
leftUniSD    = std(peakGRF.left(:,1));
leftBiMean   = mean(peakGRF.both(:,1));
leftBiSD     = std(peakGRF.both(:,1));

rightUniMean = mean(peakGRF.right(:,2));
rightUniSD   = std(peakGRF.right(:,2));
rightBiMean  = mean(peakGRF.both(:,2));
rightBiSD    = std(peakGRF.both(:,2));

% Paired t-test p-values
pLeft  = 0.0226;
pRight = 0.0645;

% Create wide-format table
GRF_WideTable = table( ...
    {'Left';'Right'}, ...
    [leftUniMean; rightUniMean], ...
    [leftUniSD; rightUniSD], ...
    [leftBiMean; rightBiMean], ...
    [leftBiSD; rightBiSD], ...
    [pLeft; pRight], ...
    'VariableNames', {'Limb','Unilateral_Mean','Unilateral_SD','Bilateral_Mean','Bilateral_SD','p_value'});

disp('--- Table 1: Peak Supporting Limb GRF (Wide Format) ---');
disp(GRF_WideTable);

%% ------------------ Table 2: Hip and Knee ROM (wide format) ------------------
% Hip and knee mean ± SD per side
hipR_UniMean = mean(jointROM.right(:,1));
hipR_UniSD   = std(jointROM.right(:,1));
hipR_BiMean  = mean(jointROM.both(:,1));
hipR_BiSD    = std(jointROM.both(:,1));
pHipR = 0.1952;

hipL_UniMean = mean(jointROM.left(:,1));
hipL_UniSD   = std(jointROM.left(:,1));
hipL_BiMean  = mean(jointROM.both(:,3));
hipL_BiSD    = std(jointROM.both(:,3));
pHipL = 0.0376;

kneeR_UniMean = mean(jointROM.right(:,2));
kneeR_UniSD   = std(jointROM.right(:,2));
kneeR_BiMean  = mean(jointROM.both(:,2));
kneeR_BiSD    = std(jointROM.both(:,2));
pKneeR = 0.7869;

kneeL_UniMean = mean(jointROM.left(:,2));
kneeL_UniSD   = std(jointROM.left(:,2));
kneeL_BiMean  = mean(jointROM.both(:,4));
kneeL_BiSD    = std(jointROM.both(:,4));
pKneeL = 0.0444;

% Create wide-format table
ROM_WideTable = table( ...
    {'Hip';'Hip';'Knee';'Knee'}, ...
    {'Right';'Left';'Right';'Left'}, ...
    [hipR_UniMean; hipL_UniMean; kneeR_UniMean; kneeL_UniMean], ...
    [hipR_UniSD; hipL_UniSD; kneeR_UniSD; kneeL_UniSD], ...
    [hipR_BiMean; hipL_BiMean; kneeR_BiMean; kneeL_BiMean], ...
    [hipR_BiSD; hipL_BiSD; kneeR_BiSD; kneeL_BiSD], ...
    [pHipR; pHipL; pKneeR; pKneeL], ...
    'VariableNames', {'Joint','Side','Unilateral_Mean','Unilateral_SD','Bilateral_Mean','Bilateral_SD','p_value'});

disp('--- Table 2: Hip and Knee ROM (Wide Format) ---');
disp(ROM_WideTable);

%% ------------------ Table 1: Peak Supporting Limb GRF (Wide Format) ------------------

% Format numeric values to 2 decimal places
GRF_TableData = {
    'Left', sprintf('%.2f', leftUniMean), sprintf('%.2f', leftUniSD), ...
    sprintf('%.2f', leftBiMean), sprintf('%.2f', leftBiSD), sprintf('%.4f', pLeft);
    'Right', sprintf('%.2f', rightUniMean), sprintf('%.2f', rightUniSD), ...
    sprintf('%.2f', rightBiMean), sprintf('%.2f', rightBiSD), sprintf('%.4f', pRight)
};

GRF_ColNames = {'Limb','Unilateral Mean','Unilateral SD','Bilateral Mean','Bilateral SD','p-value'};

% Create uifigure
uf1 = uifigure('Name','Table 1: Peak Supporting Limb GRF','Position',[100 100 700 150]);

% Create uitable
t1 = uitable(uf1, 'Data', GRF_TableData, 'ColumnName', GRF_ColNames, ...
    'Units','Normalized','Position',[0 0 1 1], 'FontSize',12);

% Export as PNG
exportapp(uf1, 'Table1_PeakGRF.png');

%% ------------------ Table 2: Hip and Knee ROM (Wide Format) ------------------

% Format numeric values to 2 decimal places and hide NaNs if any
ROM_TableData = {
    'Hip','Right', sprintf('%.2f', hipR_UniMean), sprintf('%.2f', hipR_UniSD), ...
    sprintf('%.2f', hipR_BiMean), sprintf('%.2f', hipR_BiSD), sprintf('%.4f', pHipR);
    'Hip','Left', sprintf('%.2f', hipL_UniMean), sprintf('%.2f', hipL_UniSD), ...
    sprintf('%.2f', hipL_BiMean), sprintf('%.2f', hipL_BiSD), sprintf('%.4f', pHipL);
    'Knee','Right', sprintf('%.2f', kneeR_UniMean), sprintf('%.2f', kneeR_UniSD), ...
    sprintf('%.2f', kneeR_BiMean), sprintf('%.2f', kneeR_BiSD), sprintf('%.4f', pKneeR);
    'Knee','Left', sprintf('%.2f', kneeL_UniMean), sprintf('%.2f', kneeL_UniSD), ...
    sprintf('%.2f', kneeL_BiMean), sprintf('%.2f', kneeL_BiSD), sprintf('%.4f', pKneeL)
};

ROM_ColNames = {'Joint','Side','Unilateral Mean','Unilateral SD','Bilateral Mean','Bilateral SD','p-value'};

% Create uifigure
uf2 = uifigure('Name','Table 2: Hip and Knee ROM','Position',[100 100 800 200]);

% Create uitable
t2 = uitable(uf2, 'Data', ROM_TableData, 'ColumnName', ROM_ColNames, ...
    'Units','Normalized','Position',[0 0 1 1], 'FontSize',12);

% Export as PNG
exportapp(uf2, 'Table2_HipKneeROM.png');
