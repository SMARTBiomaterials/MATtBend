function MATtBend_gui()
%% BEAM TIP TRACKING WITH XY DISPLACEMENT - GUI VERSION
% A graphical interface for tracking beam tip deflection in video files.
%
% REQUIREMENTS:
%   - MATLAB R2020a or later
%   - Computer Vision Toolbox
%   - Image Processing Toolbox
%
% USAGE:
%   Run this file. A GUI window will appear. Select your video folder,
%   choose the scale method, and click "Run Analysis".
%
% AUTHORS:
%   Matthew K. Burgess, Ryan T. Murray & Malavika Nair
%   SMART Biomaterials Research Group, University of Oxford, United Kingdom
%
% LICENSE:
%   CC BY 4.0

    % --- Create the main GUI window ---
    fig = uifigure('Name', 'MATtBend - Beam Tip Tracker', ...
                   'Position', [100 100 520 880], ...
                   'Resize', 'off');

    % --- Logo ---
    % Locate the logo relative to this script (works for both MATLAB and compiled .exe)
    scriptDir = fileparts(mfilename('fullpath'));
    logoPath = fullfile(scriptDir, 'MATtBend Logo.png');
    if isfile(logoPath)
        uiimage(fig, 'ImageSource', logoPath, ...
                'Position', [10 730 500 145], ...
                'ScaleMethod', 'fit');
    end

    % --- Video Folder Selection ---
    uilabel(fig, 'Text', 'Video Folder:', ...
            'Position', [20 695 100 22], ...
            'FontWeight', 'bold');

    folderLabel = uilabel(fig, 'Text', 'No folder selected', ...
                          'Position', [20 670 380 22], ...
                          'FontColor', [0.6 0.8 1]);

    uibutton(fig, 'Text', 'Browse...', ...
             'Position', [410 670 90 28], ...
             'ButtonPushedFcn', @(~,~) browseFolder());

    % --- Output Folder Selection ---
    uilabel(fig, 'Text', 'Output Folder:', ...
            'Position', [20 640 100 22], ...
            'FontWeight', 'bold');

    outputLabel = uilabel(fig, 'Text', 'Same as video folder', ...
                          'Position', [20 615 380 22], ...
                          'FontColor', [0.6 0.8 1]);

    uibutton(fig, 'Text', 'Browse...', ...
             'Position', [410 615 90 28], ...
             'ButtonPushedFcn', @(~,~) browseOutputFolder());

    % --- Video Format ---
    uilabel(fig, 'Text', 'Video format:', ...
            'Position', [20 580 100 22], ...
            'FontWeight', 'bold');

    formatDropdown = uidropdown(fig, ...
        'Items', {'MP4 (.mp4)', 'AVI (.avi)', 'MOV (.mov)', 'MKV (.mkv)', 'WMV (.wmv)', 'M4V (.m4v)'}, ...
        'Position', [130 580 160 22], ...
        'ValueChangedFcn', @(~,~) updateVideoCount());

    % --- Scale Method ---
    uilabel(fig, 'Text', 'Scale Method:', ...
            'Position', [20 545 100 22], ...
            'FontWeight', 'bold');

    scaleDropdown = uidropdown(fig, ...
        'Items', {'Draw scale bar on each video', 'Enter mm/pixel manually'}, ...
        'Position', [130 545 250 22], ...
        'ValueChangedFcn', @(~,~) toggleScaleInput());

    % --- mm/pixel Input ---
    mmLabel = uilabel(fig, 'Text', 'mm/pixel:', ...
                      'Position', [20 510 80 22], ...
                      'Enable', 'off');

    mmField = uieditfield(fig, 'numeric', ...
                          'Position', [130 510 100 22], ...
                          'Value', 0.1, ...
                          'Limits', [0.0001 Inf], ...
                          'Enable', 'off');

    % --- Frames to Skip ---
    uilabel(fig, 'Text', 'Frames to skip:', ...
            'Position', [20 475 100 22], ...
            'FontWeight', 'bold');

    skipField = uieditfield(fig, 'numeric', ...
                            'Position', [130 475 100 22], ...
                            'Value', 0, ...
                            'Limits', [0 Inf], ...
                            'RoundFractionalValues', 'on');

    % --- Frame Interval ---
    uilabel(fig, 'Text', 'Frame interval:', ...
            'Position', [260 475 100 22], ...
            'FontWeight', 'bold');

    intervalField = uieditfield(fig, 'numeric', ...
                                'Position', [370 475 100 22], ...
                                'Value', 1, ...
                                'Limits', [1 Inf], ...
                                'RoundFractionalValues', 'on', ...
                                'Tooltip', 'Process every Nth frame (1 = all frames)');

    % --- Output Options ---
    uilabel(fig, 'Text', 'Outputs:', ...
            'Position', [20 440 100 22], ...
            'FontWeight', 'bold');

    chkPerVideoExcel = uicheckbox(fig, 'Text', 'Per-video Excel (.xlsx)', ...
                                  'Position', [20 415 230 22], 'Value', true);
    chkMasterExcel   = uicheckbox(fig, 'Text', 'Master Excel (all videos combined)', ...
                                  'Position', [260 415 240 22], 'Value', true);
    chkDeflectionPlot = uicheckbox(fig, 'Text', 'Deflection plot', ...
                                   'Position', [20 390 230 22], 'Value', true);
    chkXYPlot         = uicheckbox(fig, 'Text', 'X/Y displacement plot', ...
                                   'Position', [260 390 240 22], 'Value', true);
    chkInitialPoints  = uicheckbox(fig, 'Text', 'Initial tracked points image', ...
                                   'Position', [20 365 230 22], 'Value', true);
    chkFinalPoints    = uicheckbox(fig, 'Text', 'Final tracked points image', ...
                                   'Position', [260 365 240 22], 'Value', true);

    % --- Run Button ---
    runBtn = uibutton(fig, 'Text', 'Run Analysis', ...
                      'Position', [20 320 480 35], ...
                      'FontSize', 14, ...
                      'FontWeight', 'bold', ...
                      'BackgroundColor', [0.2 0.6 0.2], ...
                      'FontColor', 'white', ...
                      'ButtonPushedFcn', @(~,~) runAnalysis());

    % --- Status Log ---
    uilabel(fig, 'Text', 'Status:', ...
            'Position', [20 290 60 22], ...
            'FontWeight', 'bold');

    statusArea = uitextarea(fig, ...
                            'Position', [20 20 480 270], ...
                            'Editable', 'off', ...
                            'FontName', 'Consolas', ...
                            'FontSize', 11, ...
                            'Value', {'Ready. Select a video folder and click Run Analysis.'});

    % --- State ---
    selectedFolder = '';
    selectedOutputFolder = '';

    % =====================================================================
    % CALLBACK FUNCTIONS
    % =====================================================================

    function ext = getSelectedExtension()
        % Extract file extension from the format dropdown (e.g., 'MP4 (.mp4)' -> '*.mp4')
        val = formatDropdown.Value;
        tokens = regexp(val, '\((\.\w+)\)', 'tokens');
        ext = ['*' tokens{1}{1}];
    end

    function updateVideoCount()
        if ~isempty(selectedFolder)
            ext = getSelectedExtension();
            vids = dir(fullfile(selectedFolder, ext));
            logStatus(sprintf('Format changed: %d %s files found', length(vids), ext));
        end
    end

    function browseFolder()
        folder = uigetdir('', 'Select folder containing video files');
        if folder == 0
            return;
        end
        selectedFolder = folder;
        folderLabel.Text = folder;
        folderLabel.FontColor = [0 0.85 1];

        % Count videos using selected format
        ext = getSelectedExtension();
        vids = dir(fullfile(folder, ext));
        logStatus(sprintf('Video folder: %s (%d %s files found)', folder, length(vids), ext));
    end

    function browseOutputFolder()
        folder = uigetdir('', 'Select folder to save output files');
        if folder == 0
            return;
        end
        selectedOutputFolder = folder;
        outputLabel.Text = folder;
        outputLabel.FontColor = [0 0.85 1];
        logStatus(sprintf('Output folder: %s', folder));
    end

    function toggleScaleInput()
        isManual = strcmp(scaleDropdown.Value, 'Enter mm/pixel manually');
        if isManual
            mmLabel.Enable = 'on';
            mmField.Enable = 'on';
        else
            mmLabel.Enable = 'off';
            mmField.Enable = 'off';
        end
    end

    function logStatus(msg)
        current = statusArea.Value;
        current{end+1} = msg;
        statusArea.Value = current;
        scroll(statusArea, 'bottom');
        drawnow;
    end

    function runAnalysis()
        % --- Validate inputs ---
        if isempty(selectedFolder)
            uialert(fig, 'Please select a video folder first.', 'No Folder');
            return;
        end

        ext = getSelectedExtension();
        videoFiles = dir(fullfile(selectedFolder, ext));
        if isempty(videoFiles)
            uialert(fig, sprintf('No %s files found in the selected folder.', ext), 'No Videos');
            return;
        end

        useManualScale = strcmp(scaleDropdown.Value, 'Enter mm/pixel manually');
        manualPixelToMm = mmField.Value;
        framesToSkip = skipField.Value;
        frameInterval = intervalField.Value;

        % Disable controls during processing
        runBtn.Enable = 'off';
        runBtn.Text = 'Processing...';
        drawnow;

        % Determine output folder (default to video folder)
        if isempty(selectedOutputFolder)
            outputFolder = selectedFolder;
        else
            outputFolder = selectedOutputFolder;
        end

        % Collect output options from checkboxes
        outputOpts.perVideoExcel  = chkPerVideoExcel.Value;
        outputOpts.masterExcel    = chkMasterExcel.Value;
        outputOpts.deflectionPlot = chkDeflectionPlot.Value;
        outputOpts.xyPlot         = chkXYPlot.Value;
        outputOpts.initialPoints  = chkInitialPoints.Value;
        outputOpts.finalPoints    = chkFinalPoints.Value;

        try
            processVideos(selectedFolder, videoFiles, useManualScale, ...
                          manualPixelToMm, framesToSkip, frameInterval, ...
                          outputFolder, outputOpts);
        catch ME
            logStatus(sprintf('ERROR: %s', ME.message));
            uialert(fig, ME.message, 'Error');
        end

        runBtn.Enable = 'on';
        runBtn.Text = 'Run Analysis';
    end

    % =====================================================================
    % MAIN PROCESSING FUNCTION
    % =====================================================================

    function processVideos(folderPath, videoFiles, useManualScale, ...
                           manualPixelToMm, framesToSkip, frameInterval, ...
                           outputFolder, outputOpts)

        numVideos = length(videoFiles);
        numRectangles = 1;

        pixelToMillimetersData = zeros(numVideos, 1);
        rectanglesData = cell(numVideos, 1);

        % --- PART 2: GATHER SCALE AND ROI FOR EACH VIDEO ---
        for videoIndex = 1:numVideos
            logStatus(sprintf('Setting up Video %d of %d: %s', ...
                videoIndex, numVideos, videoFiles(videoIndex).name));

            videoFileName = fullfile(folderPath, videoFiles(videoIndex).name);
            videoReader = VideoReader(videoFileName);
            videoReader.CurrentTime = framesToSkip / videoReader.FrameRate;
            objectFrame = readFrame(videoReader);

            % --- Scale ---
            if useManualScale
                pixelToMillimetersData(videoIndex) = manualPixelToMm;
            else
                hFig = figure;
                imshow(objectFrame);
                title({['VIDEO ' num2str(videoIndex) ': Draw Scale Bar'], ...
                       'Draw a line and then double-click it'});
                scaleBar = drawline('Color', 'r', 'LineWidth', 2);
                wait(scaleBar);

                scaleLengthPixels = norm(scaleBar.Position(2,:) - scaleBar.Position(1,:));

                prompt = {'Enter the known distance for the scale bar (in millimeters):'};
                answer = inputdlg(prompt, 'Scale Input', [1 50], {'1'});
                knownDistance = str2double(answer{1});

                pixelToMillimetersData(videoIndex) = knownDistance / scaleLengthPixels;
                close(hFig);
            end
            logStatus(sprintf('  -> Pixel-to-mm ratio: %f', pixelToMillimetersData(videoIndex)));

            % --- ROI Rectangle ---
            rectangles = cell(numRectangles, 1);
            hFig = figure;
            imshow(objectFrame);
            title({['VIDEO ' num2str(videoIndex) ': Draw Rectangle Around Beam Tip'], ...
                   'Double-click rectangle to finalize'});

            for i = 1:numRectangles
                rect = drawrectangle();
                wait(rect);
                rectangles{i} = rect.Position;
            end
            rectanglesData{videoIndex} = rectangles;
            close(hFig);
        end

        logStatus('--- All videos set up. Starting analysis. ---');

        % Pre-allocate for master file
        allTimeVectors = cell(numVideos, 1);
        allAbsoluteDeflections = cell(numVideos, 1);
        allXDisplacements = cell(numVideos, 1);
        allYDisplacements = cell(numVideos, 1);
        videoNames = cell(numVideos, 1);

        % --- PART 3: MAIN PROCESSING LOOP ---
        for videoIndex = 1:numVideos
            logStatus(sprintf('Processing Video %d of %d: %s', ...
                videoIndex, numVideos, videoFiles(videoIndex).name));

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
                error('No features detected in rectangle for Video %d. Try a larger rectangle.', videoIndex);
            end

            initialize(tracker, points.Location, objectFrame);
            initialCentroid = mean(points.Location, 1);

            % Save initial points image
            if outputOpts.initialPoints
                try
                    figP = figure('Name', sprintf('Video %d - Initial tracked points', videoIndex));
                    imshow(objectFrame); hold on;
                    plot(points.Location(:,1), points.Location(:,2), 'g+', 'MarkerSize', 8, 'LineWidth', 1.5);
                    title(sprintf('Video %d: Initial tracked points (%d points)', videoIndex, size(points.Location,1)));
                    hold off;
                    saveas(figP, fullfile(outputFolder, sprintf('video_%d_initial_tracked_points.png', videoIndex)));
                catch
                end
            end

            % Pre-allocate
            numFramesEstimate = floor(videoReader.NumFrames - framesToSkip);
            if isnan(numFramesEstimate) || numFramesEstimate <= 0
                numFramesEstimate = 10000;
            end
            timeVector = zeros(numFramesEstimate, 1);
            centroidsOverTime = zeros(numFramesEstimate, 2);

            frameCount = 0;
            lastFrame = [];
            lastTrackedPoints = [];
            lastValidity = [];

            % Frame-by-frame tracking
            while hasFrame(videoReader)
                frameCount = frameCount + 1;
                frame = readFrame(videoReader);

                if frameInterval > 1
                    for k = 1:(frameInterval - 1)
                        if hasFrame(videoReader), readFrame(videoReader); else, break; end
                    end
                end

                [pts, validity] = tracker(frame);

                lastFrame = frame;
                lastTrackedPoints = pts;
                lastValidity = validity;

                if ~any(validity)
                    if frameCount > 1
                        currentCentroid = centroidsOverTime(frameCount-1, :);
                    else
                        currentCentroid = initialCentroid;
                    end
                else
                    currentCentroid = mean(pts(validity, :), 1);
                end

                centroidsOverTime(frameCount, :) = currentCentroid;
                timeVector(frameCount) = videoReader.CurrentTime;
            end

            % Trim arrays
            timeVector = timeVector(1:frameCount);
            centroidsOverTime = centroidsOverTime(1:frameCount, :);

            % Calculate deflection
            deltaPositions = centroidsOverTime - initialCentroid;

            tipDeflectionPixels = vecnorm(deltaPositions, 2, 2);
            tipDeflectionMillimeters = tipDeflectionPixels * pixelsToMillimeters;

            xDisplacementPixels = deltaPositions(:, 1);
            yDisplacementPixels = -deltaPositions(:, 2);

            xDisplacementMillimeters = xDisplacementPixels * pixelsToMillimeters;
            yDisplacementMillimeters = yDisplacementPixels * pixelsToMillimeters;

            % Save to Excel
            [~, baseName, ~] = fileparts(videoFiles(videoIndex).name);

            if outputOpts.perVideoExcel
                excelFilename = fullfile(outputFolder, [baseName, '.xlsx']);
                sheetName = sanitizeSheetName(baseName);

                outputTable = table(timeVector, tipDeflectionMillimeters, ...
                    xDisplacementMillimeters, yDisplacementMillimeters, ...
                    'VariableNames', {'Time_s', 'AbsoluteDeflection_mm', 'XDisplacement_mm', 'YDisplacement_mm'});

                try
                    writetable(outputTable, excelFilename, 'Sheet', sheetName);
                catch
                    writetable(outputTable, excelFilename, 'Sheet', 'Sheet1');
                end
                logStatus(sprintf('  -> Data saved to %s', excelFilename));
            end

            % Store for master file
            videoNames{videoIndex} = baseName;
            allTimeVectors{videoIndex} = timeVector;
            allAbsoluteDeflections{videoIndex} = tipDeflectionMillimeters;
            allXDisplacements{videoIndex} = xDisplacementMillimeters;
            allYDisplacements{videoIndex} = yDisplacementMillimeters;

            % --- Plots ---
            if outputOpts.deflectionPlot
                figure('Name', ['Video ' num2str(videoIndex) ' - Tip Deflection']);
                plot(timeVector, tipDeflectionMillimeters, 'LineWidth', 2);
                title(['Tip Deflection Over Time - Video ' num2str(videoIndex)]);
                xlabel('Time (s)'); ylabel('Absolute Deflection (mm)'); grid on;
            end

            if outputOpts.xyPlot
                figure('Name', ['Video ' num2str(videoIndex) ' - X and Y Displacement']);
                hold on;
                plot(timeVector, xDisplacementMillimeters, 'LineWidth', 2, 'DisplayName', 'X (rightward +)');
                plot(timeVector, yDisplacementMillimeters, 'LineWidth', 2, 'DisplayName', 'Y (upward +)');
                hold off;
                title(['X and Y Displacement - Video ' num2str(videoIndex)]);
                xlabel('Time (s)'); ylabel('Displacement (mm)');
                legend('Location', 'best'); grid on;
            end

            % Final tracked points
            if outputOpts.finalPoints
                try
                    if ~isempty(lastFrame)
                        figF = figure('Name', sprintf('Video %d - Final tracked points', videoIndex));
                        imshow(lastFrame); hold on;
                        if ~isempty(lastTrackedPoints) && any(lastValidity)
                            plot(lastTrackedPoints(lastValidity,1), lastTrackedPoints(lastValidity,2), 'r.', 'MarkerSize', 10);
                        end
                        title(sprintf('Video %d: Final tracked points (valid: %d)', videoIndex, sum(lastValidity)));
                        hold off;
                        saveas(figF, fullfile(outputFolder, sprintf('video_%d_final_tracked_points.png', videoIndex)));
                    end
                catch
                end
            end
        end

        logStatus('--- Analysis complete for all videos. ---');

        % --- PART 4: MASTER EXCEL FILE ---
        if outputOpts.masterExcel
            logStatus('Creating master Excel file...');

            maxLength = 0;
            for i = 1:numVideos
                if length(allTimeVectors{i}) > maxLength
                    maxLength = length(allTimeVectors{i});
                end
            end

            longestIdx = 1;
            for i = 1:numVideos
                if length(allTimeVectors{i}) == maxLength
                    longestIdx = i; break;
                end
            end
            masterTimeVector = allTimeVectors{longestIdx};

            for i = 1:numVideos
                currentLength = length(allTimeVectors{i});
                if currentLength < maxLength
                    pad = maxLength - currentLength;
                    allAbsoluteDeflections{i} = [allAbsoluteDeflections{i}; NaN(pad, 1)];
                    allXDisplacements{i} = [allXDisplacements{i}; NaN(pad, 1)];
                    allYDisplacements{i} = [allYDisplacements{i}; NaN(pad, 1)];
                end
            end

            masterData = masterTimeVector;
            varNames = {'Time_s'};
            for i = 1:numVideos
                masterData = [masterData, allAbsoluteDeflections{i}, allXDisplacements{i}, allYDisplacements{i}]; %#ok<AGROW>
                varNames{end+1} = [videoNames{i} '_AbsDeflection_mm'];  %#ok<AGROW>
                varNames{end+1} = [videoNames{i} '_XDisp_mm'];          %#ok<AGROW>
                varNames{end+1} = [videoNames{i} '_YDisp_mm'];          %#ok<AGROW>
            end

            masterTable = array2table(masterData, 'VariableNames', varNames);
            dateStr = datestr(now, 'yyyy-mm-dd');
            masterFilename = fullfile(outputFolder, ['Master_Analysis_' dateStr '.xlsx']);

            try
                writetable(masterTable, masterFilename, 'Sheet', 'All_Videos');
                logStatus(sprintf('Master file created: %s', masterFilename));
                logStatus(sprintf('  %d rows, %d columns (%d videos)', ...
                    height(masterTable), width(masterTable), numVideos));
            catch ME
                logStatus(sprintf('WARNING: Could not create master file: %s', ME.message));
            end
        end

        logStatus('--- All processing complete! ---');
    end
end

%% Helper Functions

function s = sanitizeSheetName(name)
    s = regexprep(name, '[:\\\/\?\*\[\]]', '_');
    s = strtrim(s);
    if length(s) > 31
        s = s(1:31);
    end
    if isempty(s)
        s = 'Sheet1';
    end
end
