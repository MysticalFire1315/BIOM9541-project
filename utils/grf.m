function results = getTakeoffFromGRF(T, name)
% findValleysBeforeZero
% -----------------------------------------
% Computes the sum of columns 3 and 12.
% Finds zero segments.
% For each zero segment, looks backward and finds the point where
% the gradient changes from negative --> positive (a valley).
%
% Returns: [time_of_valley, time_of_zero_start]

    % ---- Extract time and compute sum of 2 columns ----
    time = T.time;
    sumForce = T{:,3} + T{:,12};

    % ---- Compute derivative to detect valleys ----
    d = diff(sumForce);

    % Valley = negative slope followed by positive slope
    valleyIdx = find(d(1:end-1) < 0 & d(2:end) > 0) + 1;

    % ---- Find zero-segment starts ----
    zeroIdx = find(sumForce == 0);
    if isempty(zeroIdx)
        results = [];
        return;
    end

    zeroEdges = diff(zeroIdx) > 1;            % split between clusters
    zeroStarts = [zeroIdx(1); zeroIdx(find(zeroEdges) + 1)];

    % ---- For each zero segment, find the closest valley before it ----
    results = [];
    for k = 1:length(zeroStarts)
        zStart = zeroStarts(k);

        % Last valley before the zero drop
        candidate = valleyIdx(valleyIdx < zStart);

        if ~isempty(candidate)
            valley = candidate(end);
            results = [results; time(valley), time(zStart)];
        end
    end

    % ---- Display graph ----
    figure;
    hold on;
    plot(T.time, T{:, [3 12]});
    plot(T.time, sumForce);
    legend('Left Ground Force', ...
        'Right Ground Force', ...
        'Combined Ground Force');
    title(name);
end

function plotOriginalSegments(T, segments, colNames, plotName)
% plotOriginalSegments(T, segments, colNames)
%
% T         : Original table
% segments  : Nx2 matrix [valley_time, zero_time]
% colNames  : Cell array of column names to plot
% plotName  : Title of plot
%
% Produces a plot where each segment and each column gets its
% own line and a legend entry:
%   Segment_1_colName
%   Segment_1_otherColName
%   Segment_2_colName
%   ...

    time = T.time;
    nSeg = size(segments,1);
    nCols = length(colNames);

    figure; hold on; grid on;

    legendEntries = {};
    lineHandles = [];

    for s = 1:nSeg
        t1 = segments(s,1);
        t2 = segments(s,2);

        % Boolean mask for this segment
        idx = (time >= t1 & time <= t2);

        % Normalize time
        t_seg = time(idx) - t1;

        for c = 1:nCols
            colName = colNames{c};
            y = T{idx, colName};

            % Plot line and capture handle
            h = plot(t_seg, y, 'LineWidth', 1.4);

            lineHandles(end+1) = h;
            legendEntries{end+1} = sprintf("Trial_%d_%s", s, colName);
        end
    end

    xlabel("Normalized Time (s)");
    ylabel("Force (N)");
    title(plotName);
    legend(lineHandles, legendEntries, 'Interpreter', 'none');
end

function alignedSegments = alignSegmentsToShortest(segments)
% segments: Nx2 matrix [valley_time, zero_time]
% alignedSegments: Nx2 matrix adjusted so all durations match the shortest

    % Duration of each segment
    durations = segments(:,2) - segments(:,1);

    % Shortest duration
    minDuration = min(durations);

    alignedSegments = zeros(size(segments));

    for i = 1:size(segments,1)
        t_end   = segments(i,2);             % zero-time
        t_start = t_end - minDuration;       % normalized start time

        alignedSegments(i,:) = [t_start, t_end];
    end
end



trialTypes = ["both" "left" "right"];
allSegments = [];   % global storage
segmentsPerTrial = cell(size(trialTypes));

% ---- First pass: load all segments ----
for i = 1:length(trialTypes)
    trialType = trialTypes(i);

    T = readtable("../working/" + trialType + "/grf.mot", ...
        "FileType","text", "Delimiter","\t");

    seg = getTakeoffFromGRF(T, "GRF during " + trialType + " foot takeoff");
    segmentsPerTrial{i} = seg;

    allSegments = [allSegments; seg];   % accumulate for global shortest check
end

% ---- Determine global shortest duration ----
allDurations = allSegments(:,2) - allSegments(:,1);
globalMinDuration = min(allDurations);

fprintf("\n*** Global shortest segment duration = %.5f seconds ***\n", globalMinDuration);


function alignedSegments = alignToDuration(segments, duration)
% Align all segments to the same duration
% keeping their zero-time fixed at segments(:,2)

    n = size(segments,1);
    alignedSegments = zeros(n,2);

    for i = 1:n
        t_end   = segments(i,2);        % zero time stays fixed
        t_start = t_end - duration;     % shift start upward

        alignedSegments(i,:) = [t_start, t_end];
    end
end


% ---- Second pass: align and plot ----
for i = 1:length(trialTypes)
    trialType = trialTypes(i);

    T = readtable("../working/" + trialType + "/grf.mot", ...
        "FileType","text", "Delimiter","\t");

    originalSeg = segmentsPerTrial{i};

    fprintf("\n===== Trial Type: %s =====\n", trialType);
    disp("Original segments:");
    disp(originalSeg);

    alignedSeg = alignToDuration(originalSeg, globalMinDuration);

    disp("Aligned to global shortest duration:");
    disp(alignedSeg);

    plotOriginalSegments(T, alignedSeg, ...
        {"left_ground_force_vy", "right_ground_force_vy"}, ...
        "Aligned GRF Segments: " + trialType);
end
