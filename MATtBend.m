%% BEAM TIP TRACKING WITH XY DISPLACEMENT
% Tracks beam tip deflection in video files and outputs time-series data
% for absolute deflection, X displacement, and Y displacement.
%
% REQUIREMENTS:
%   - MATLAB R2020a or later
%   - Computer Vision Toolbox (for vision.PointTracker, detectMinEigenFeatures)
%   - Image Processing Toolbox (for drawline, drawrectangle)
%
% USAGE:
%   1. Run this script
%   2. Select the folder containing your .mp4 video files
%   3. Choose how to define the scale:
%      (a) Draw a scale bar on the first frame of each video, OR
%      (b) Enter a known mm/pixel value directly
%   4. Draw a rectangle around the beam tip on each video
%   5. Results are saved as Excel files in the video folder
%
% COORDINATE CONVENTION:
%   Positive X = rightward movement
%   Positive Y = upward movement (flipped from image coordinates)
%
% OUTPUT:
%   - One .xlsx per video with columns: Time_s, AbsoluteDeflection_mm,
%     XDisplacement_mm, YDisplacement_mm
%   - A master .xlsx combining all videos side-by-side
%   - PNG images showing initial and final tracked points per video
%
% AUTHORS:
%   Matthew K. Burgess, Ryan T. Murray & Malavika Nair
%   SMART Biomaterials Research Group, University of Oxford, United Kingdom
%
% LICENSE:
%   CC BY 4.0

% Clear workspace, command window, and close all figures
clc;
clear;
close all;

% --- PART 1: SETUP AND USER INPUT ---

% Prompt user to select the folder containing videos
folderPath = uigetdir('', 'Select the folder containing your .mp4 video files');
if folderPath == 0
    error('No folder selected. Exiting.');
end

% Get a list of all video files in the folder
videoFiles = dir(fullfile(folderPath, '*.mp4'));
if isempty(videoFiles)
    error('No .mp4 files found in the selected folder.');
end
fprintf('Found %d video file(s) in:\n  %s\n\n', length(videoFiles), folderPath);

% --- Configuration ---
numRectangles = 1;  % Track only the tip
framesToSkip = 0;   % Number of initial frames to skip for stabilisation

% --- Scale Definition Method ---
% Ask the user how they want to define the pixel-to-mm conversion
scaleMethod = questdlg( ...
    'How would you like to define the scale?', ...
    'Scale Method', ...
    'Draw scale bar on each video', ...
    'Enter mm/pixel value manually', ...
    'Draw scale bar on each video');

if isempty(scaleMethod)
    error('No scale method selected. Exiting.');
end

useManualScale = strcmp(scaleMethod, 'Enter mm/pixel value manually');

% If manual, get the value now (applied to all videos)
manualPixelToMm = NaN;
if useManualScale
    prompt = {'Enter the distance per pixel (mm/pixel):'};
    dlgtitle = 'Manual Scale Input';
    dims = [1 50];
    definput = {'0.1'};
    answer = inputdlg(prompt, dlgtitle, dims, definput);
    if isempty(answer)
        error('No value entered. Exiting.');
    end
    manualPixelToMm = str2double(answer{1});
    if isnan(manualPixelToMm) || manualPixelToMm <= 0
        error('Invalid mm/pixel value. Must be a positive number.');
    end
    fprintf('Using manual scale: %.6f mm/pixel for all videos.\n\n', manualPixelToMm);
end

% --- Pre-allocate arrays to store user-defined data for each video ---
pixelToMillimetersData = zeros(length(videoFiles), 1);
rectanglesData = cell(length(videoFiles), 1);

% --- PART 2: GATHER SCALE AND ROI FOR EACH VIDEO ---

for videoIndex = 1:length(videoFiles)
    fprintf('Setting up Video %d of %d: %s\n', videoIndex, length(videoFiles), videoFiles(videoIndex).name);

    videoFileName = fullfile(folderPath, videoFiles(videoIndex).name);
    videoReader = VideoReader(videoFileName);

    % Skip initial frames
    videoReader.CurrentTime = framesToSkip / videoReader.FrameRate;

    % Read the first relevant frame
    objectFrame = readFrame(videoReader);

    % --- Step 2.1: Define the Scale ---
    if useManualScale
        % Use the manually entered value for all videos
        pixelToMillimetersData(videoIndex) = manualPixelToMm;
    else
        % Draw scale bar interactively
        figure;
        imshow(objectFrame);
        title({['VIDEO ' num2str(videoIndex) ': Draw Scale Bar'], ...
               'Draw a line and then double-click it'});
        scaleBar = drawline('Color', 'r', 'LineWidth', 2);
        wait(scaleBar);

        scaleLengthPixels = norm(scaleBar.Position(2, :) - scaleBar.Position(1, :));

        prompt = {'Enter the known distance for the scale bar (in millimeters):'};
        dlgtitle = 'Scale Input';
        dims = [1 50];
        definput = {'1'};
        answer = inputdlg(prompt, dlgtitle, dims, definput);
        knownDistance = str2double(answer{1});

        pixelToMillimetersData(videoIndex) = knownDistance / scaleLengthPixels;
        close(gcf);
    end
    fprintf('  -> Pixel-to-mm ratio for Video %d: %f\n', videoIndex, pixelToMillimetersData(videoIndex));

    % --- Step 2.2: Define the Tracking Rectangle for the Tip ---
    rectangles = cell(numRectangles, 1);

    figure;
    imshow(objectFrame);
    title({['VIDEO ' num2str(videoIndex) ': Draw Rectangle Around Beam Tip'], ...
           'Double-click rectangle to finalize'});

    for i = 1:numRectangles
        rect = drawrectangle();
        wait(rect);
        rectangles{i} = rect.Position;
    end

    rectanglesData{videoIndex} = rectangles;
    close(gcf);
end

fprintf('\n--- All videos have been set up. Starting analysis. ---\n');

% --- Pre-allocate cell arrays for master Excel file ---
allTimeVectors = cell(length(videoFiles), 1);
allAbsoluteDeflections = cell(length(videoFiles), 1);
allXDisplacements = cell(length(videoFiles), 1);
allYDisplacements = cell(length(videoFiles), 1);
videoNames = cell(length(videoFiles), 1);

% --- PART 3: MAIN VIDEO PROCESSING LOOP ---

for videoIndex = 1:length(videoFiles)
    fprintf('Processing Video %d of %d: %s\n', videoIndex, length(videoFiles), videoFiles(videoIndex).name);

    % --- Step 3.1: Initialisation ---
    pixelsToMillimeters = pixelToMillimetersData(videoIndex);
    rectangles = rectanglesData{videoIndex};

    videoFileName = fullfile(folderPath, videoFiles(videoIndex).name);
    videoReader = VideoReader(videoFileName);
    videoReader.CurrentTime = framesToSkip / videoReader.FrameRate;

    objectFrame = readFrame(videoReader);

    % Initialise tracker
    tracker = vision.PointTracker('MaxBidirectionalError', 1, 'BlockSize', [31 31]);
    points = detectMinEigenFeatures(rgb2gray(objectFrame), 'ROI', rectangles{1});

    if isempty(points)
        error('No features detected in the rectangle for Video %d. Try a larger rectangle or one with more texture.', videoIndex);
    end

    initialize(tracker, points.Location, objectFrame);
    initialCentroid = mean(points.Location, 1);

    % Show and save initial detected points
    try
        figPoints = figure('Name', sprintf('Video %d - Initial tracked points', videoIndex));
        imshow(objectFrame); hold on;
        plot(points.Location(:,1), points.Location(:,2), 'g+', 'MarkerSize', 8, 'LineWidth', 1.5);
        title(sprintf('Video %d: Initial tracked points (%d points)', videoIndex, size(points.Location,1)));
        hold off;
        saveas(figPoints, fullfile(folderPath, sprintf('video_%d_initial_tracked_points.png', videoIndex)));
    catch ME
        warning('Could not display/save initial tracked points for video %d: %s', videoIndex, ME.message);
    end

    % Pre-allocate memory
    numFramesEstimate = floor(videoReader.NumFrames - framesToSkip);
    if isnan(numFramesEstimate) || numFramesEstimate <= 0
        numFramesEstimate = 10000;
    end
    timeVector = zeros(numFramesEstimate, 1);
    centroidsOverTime = zeros(numFramesEstimate, 2);

    frameCount = 0;
    frameInterval = 1;  % Set to >1 to skip frames for speed

    lastFrame = [];
    lastTrackedPoints = [];
    lastValidity = [];

    % --- Step 3.2: Frame-by-Frame Tracking ---
    while hasFrame(videoReader)
        frameCount = frameCount + 1;
        frame = readFrame(videoReader);

        % Skip frames if interval > 1
        if frameInterval > 1
            for k = 1:(frameInterval - 1)
                if hasFrame(videoReader), readFrame(videoReader); else, break; end
            end
        end

        [points, validity] = tracker(frame);

        lastFrame = frame;
        lastTrackedPoints = points;
        lastValidity = validity;

        if ~any(validity)
            warning('Tracker lost all points at frame %d. Using last known centroid.', frameCount);
            if frameCount > 1
                currentCentroid = centroidsOverTime(frameCount-1, :);
            else
                currentCentroid = initialCentroid;
            end
        else
            currentCentroid = mean(points(validity, :), 1);
        end

        centroidsOverTime(frameCount, :) = currentCentroid;
        timeVector(frameCount) = videoReader.CurrentTime;
    end

    % --- Step 3.3: Post-Processing ---
    timeVector = timeVector(1:frameCount);
    centroidsOverTime = centroidsOverTime(1:frameCount, :);

    deltaPositions = centroidsOverTime - initialCentroid;

    % Absolute deflection
    tipDeflectionPixels = vecnorm(deltaPositions, 2, 2);
    tipDeflectionMillimeters = tipDeflectionPixels * pixelsToMillimeters;

    % X and Y displacement
    xDisplacementPixels = deltaPositions(:, 1);
    yDisplacementPixels = -deltaPositions(:, 2);  % Flip Y (image coords are inverted)

    xDisplacementMillimeters = xDisplacementPixels * pixelsToMillimeters;
    yDisplacementMillimeters = yDisplacementPixels * pixelsToMillimeters;

    % --- Step 3.4: Save to Excel ---
    [~, baseName, ~] = fileparts(videoFiles(videoIndex).name);
    excelFilename = fullfile(folderPath, [baseName, '.xlsx']);
    sheetName = sanitizeSheetName(baseName);

    outputTable = table(timeVector, tipDeflectionMillimeters, xDisplacementMillimeters, yDisplacementMillimeters, ...
                       'VariableNames', {'Time_s', 'AbsoluteDeflection_mm', 'XDisplacement_mm', 'YDisplacement_mm'});

    try
        writetable(outputTable, excelFilename, 'Sheet', sheetName);
    catch ME
        warning('Could not write with sheet name "%s" (error: %s). Falling back to Sheet1.', sheetName, ME.message);
        writetable(outputTable, excelFilename, 'Sheet', 'Sheet1');
    end

    fprintf('  -> Data for Video %d saved to %s (sheet: %s)\n', videoIndex, excelFilename, sheetName);

    % Store for master file
    videoNames{videoIndex} = baseName;
    allTimeVectors{videoIndex} = timeVector;
    allAbsoluteDeflections{videoIndex} = tipDeflectionMillimeters;
    allXDisplacements{videoIndex} = xDisplacementMillimeters;
    allYDisplacements{videoIndex} = yDisplacementMillimeters;

    % --- Step 3.5: Plots ---

    % Absolute deflection
    figure('Name', ['Video ' num2str(videoIndex) ' - Tip Deflection']);
    plot(timeVector, tipDeflectionMillimeters, 'LineWidth', 2);
    title(['Tip Deflection Over Time - Video ' num2str(videoIndex)]);
    xlabel('Time (s)');
    ylabel('Absolute Deflection (mm)');
    grid on;

    % X and Y displacement
    figure('Name', ['Video ' num2str(videoIndex) ' - X and Y Displacement']);
    hold on;
    plot(timeVector, xDisplacementMillimeters, 'LineWidth', 2, 'DisplayName', 'X Displacement (positive = rightward)');
    plot(timeVector, yDisplacementMillimeters, 'LineWidth', 2, 'DisplayName', 'Y Displacement (positive = upward)');
    hold off;
    title(['X and Y Displacement Over Time - Video ' num2str(videoIndex)]);
    xlabel('Time (s)');
    ylabel('Displacement (mm)');
    legend('Location', 'best');
    grid on;

    % Final tracked points overlay
    try
        if ~isempty(lastFrame)
            figFinal = figure('Name', sprintf('Video %d - Final tracked points', videoIndex));
            imshow(lastFrame); hold on;
            if ~isempty(lastTrackedPoints) && any(lastValidity)
                plot(lastTrackedPoints(lastValidity,1), lastTrackedPoints(lastValidity,2), 'r.', 'MarkerSize', 10);
            end
            title(sprintf('Video %d: Final tracked points (valid: %d)', videoIndex, sum(lastValidity)));
            hold off;
            saveas(figFinal, fullfile(folderPath, sprintf('video_%d_final_tracked_points.png', videoIndex)));
        end
    catch ME
        warning('Could not display/save final tracked points for video %d: %s', videoIndex, ME.message);
    end
end

fprintf('\n--- Analysis complete for all videos. ---\n');

% --- PART 4: MASTER EXCEL FILE ---
fprintf('\n--- Creating master Excel file ---\n');

maxLength = 0;
for i = 1:length(allTimeVectors)
    if length(allTimeVectors{i}) > maxLength
        maxLength = length(allTimeVectors{i});
    end
end

longestIdx = 1;
for i = 1:length(allTimeVectors)
    if length(allTimeVectors{i}) == maxLength
        longestIdx = i;
        break;
    end
end
masterTimeVector = allTimeVectors{longestIdx};

% Pad shorter arrays with NaN
for i = 1:length(videoFiles)
    currentLength = length(allTimeVectors{i});
    if currentLength < maxLength
        paddingLength = maxLength - currentLength;
        allAbsoluteDeflections{i} = [allAbsoluteDeflections{i}; NaN(paddingLength, 1)];
        allXDisplacements{i} = [allXDisplacements{i}; NaN(paddingLength, 1)];
        allYDisplacements{i} = [allYDisplacements{i}; NaN(paddingLength, 1)];
    end
end

% Build master table
masterData = masterTimeVector;
varNames = {'Time_s'};

for i = 1:length(videoFiles)
    videoName = videoNames{i};
    masterData = [masterData, allAbsoluteDeflections{i}, allXDisplacements{i}, allYDisplacements{i}];
    varNames{end+1} = [videoName '_AbsoluteDeflection_mm']; %#ok<AGROW>
    varNames{end+1} = [videoName '_XDisplacement_mm'];       %#ok<AGROW>
    varNames{end+1} = [videoName '_YDisplacement_mm'];       %#ok<AGROW>
end

masterTable = array2table(masterData, 'VariableNames', varNames);

dateStr = datestr(now, 'yyyy-mm-dd');
masterFilename = fullfile(folderPath, ['Master_Analysis_' dateStr '.xlsx']);

try
    writetable(masterTable, masterFilename, 'Sheet', 'All_Videos');
    fprintf('  -> Master file created: %s\n', masterFilename);
    fprintf('  -> Total rows: %d, Total columns: %d (%d videos x 3 columns + Time)\n', ...
            height(masterTable), width(masterTable), length(videoFiles));
catch ME
    warning('Could not create master Excel file: %s', ME.message);
end

fprintf('\n--- All processing complete! ---\n');

%% Helper Functions

function s = sanitizeSheetName(name)
    % Remove invalid Excel sheet name characters: : \ / ? * [ ]
    s = regexprep(name, '[:\\\/\?\*\[\]]', '_');
    s = strtrim(s);
    if length(s) > 31
        s = s(1:31);
    end
    if isempty(s)
        s = 'Sheet1';
    end
end
