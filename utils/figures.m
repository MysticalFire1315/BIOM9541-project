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

    % Display graph
    figure;
    hold on;
    plot(T.time, T{:, [3 12]});
    plot(T.time, sumForce, 'LineWidth', 1.2);
    legend('Left Ground Force', 'Right Ground Force', 'Combined Ground Force');
    title(name);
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

%% --- MATLAB: Extended Figure Generation for Report ---

trialTypes = ["both", "left", "right"];
colGRF = {"left_ground_force_vy", "right_ground_force_vy"};
colHipKnee = {"hip_flexion_r", "hip_flexion_l", "knee_angle_r", "knee_angle_l"};

% Storage for peak values
GRF_peaks = [];
ROM_peaks = [];

%% --- First: Compute peaks for each trial type ---
for i = 1:length(trialTypes)
    trialType = trialTypes(i);
    
    % Load data
    T_grf = readtable("../working/" + trialType + "/grf.mot", "FileType","text","Delimiter","\t");
    T_ik  = readtable("../working/" + trialType + "/ik.mot", "FileType","text","Delimiter","\t");
    
    % Get aligned segments
    seg = segmentsPerTrial{i};  % from previous alignment code
    alignedSeg = alignToDuration(seg, globalMinDuration);
    
    for s = 1:size(alignedSeg,1)
        t1 = alignedSeg(s,1);
        t2 = alignedSeg(s,2);
        
        idx_grf = (T_grf.time >= t1 & T_grf.time <= t2);
        idx_ik  = (T_ik.time  >= t1 & T_ik.time  <= t2);
        
        % Peak GRF per limb
        left_peak  = max(T_grf{idx_grf, colGRF{1}});
        right_peak = max(T_grf{idx_grf, colGRF{2}});
        GRF_peaks = [GRF_peaks; {trialType, left_peak, right_peak}];
        
        % Peak ROM per joint
        hipR_peak  = max(T_ik{idx_ik, colHipKnee{1}});
        hipL_peak  = max(T_ik{idx_ik, colHipKnee{2}});
        kneeR_peak = max(T_ik{idx_ik, colHipKnee{3}});
        kneeL_peak = max(T_ik{idx_ik, colHipKnee{4}});
        ROM_peaks  = [ROM_peaks; {trialType, hipR_peak, hipL_peak, kneeR_peak, kneeL_peak}];
    end
end

%% --- Updated Time-Normalized Joint Angle Plots ---
for i = 1:length(trialTypes)
    trialType = trialTypes(i);
    T_ik  = readtable("../working/" + trialType + "/ik.mot", "FileType","text","Delimiter","\t");
    seg   = segmentsPerTrial{i};
    alignedSeg = alignToDuration(seg, globalMinDuration);

    for s = 1:size(alignedSeg,1)
        t1 = alignedSeg(s,1);
        t2 = alignedSeg(s,2);
        idx_ik  = (T_ik.time  >= t1 & T_ik.time  <= t2);
        
        % Time-normalize
        t_seg = (T_ik.time(idx_ik) - t1)/(t2-t1);
        
        figure(200+i); hold on; grid on;

        switch trialType
            case "both"
                % Bilateral: plot all joints
                plot(t_seg, T_ik{idx_ik, "hip_flexion_r"}, 'LineWidth',1.5);
                plot(t_seg, T_ik{idx_ik, "hip_flexion_l"}, 'LineWidth',1.5);
                plot(t_seg, T_ik{idx_ik, "knee_angle_r"}, 'LineWidth',1.5);
                plot(t_seg, T_ik{idx_ik, "knee_angle_l"}, 'LineWidth',1.5);
                legend('Hip R','Hip L','Knee R','Knee L');
                
            case "right"
                % Right unilateral: plot only right limb
                plot(t_seg, T_ik{idx_ik, "hip_flexion_r"}, 'LineWidth',1.5);
                plot(t_seg, T_ik{idx_ik, "knee_angle_r"}, 'LineWidth',1.5);
                legend('Hip R','Knee R');
                
            case "left"
                % Left unilateral: plot only left limb
                plot(t_seg, T_ik{idx_ik, "hip_flexion_l"}, 'LineWidth',1.5);
                plot(t_seg, T_ik{idx_ik, "knee_angle_l"}, 'LineWidth',1.5);
                legend('Hip L','Knee L');
        end
        
        xlabel('Normalized Time');
        ylabel('Joint Angle (deg)');
        title(['Joint Angles Time-Normalized: ', trialType, ' Takeoff']);
    end
end
