clc; clear;

% For simplicity, select the "Nii_for_MPM" folder. It will do a "double
% recursion" to get the folders inside the time-folders.
TimeFolders = dir(uigetdir());
TimeFolders = TimeFolders(cellfun(@(x) x, {TimeFolders.isdir}));
TimeFolders = TimeFolders(cellfun(@(x) (~strcmp('.',x) & ~strcmp('..',x)), {TimeFolders.name}));

for indx_timefolders = 1:numel(TimeFolders)
    % Rename folder here
    RenamedFolder = strrep(TimeFolders(indx_timefolders).name, 'PRISMA_TS190922','PRISMA_TS190822');
    RenamedFolder = erase(RenamedFolder,'PRISMA_TS');
    RenamedFolder = erase(RenamedFolder,'PRISMA_FF');
    
    if ~strcmp(RenamedFolder,TimeFolders(indx_timefolders).name)
        movefile(fullfile(TimeFolders(indx_timefolders).folder,TimeFolders(indx_timefolders).name),...
                 fullfile(TimeFolders(indx_timefolders).folder,RenamedFolder));
    end

    MPMFolders = dir(fullfile(TimeFolders(indx_timefolders).folder,RenamedFolder));
    MPMFolders = MPMFolders(cellfun(@(x) x, {MPMFolders.isdir}));
    MPMFolders = MPMFolders(cellfun(@(x) (~strcmp('.',x) & ~strcmp('..',x)), {MPMFolders.name}));

    for indx_folders = 1:numel(MPMFolders)
        rename_files(fullfile(MPMFolders(indx_folders).folder,MPMFolders(indx_folders).name));
    end
end

function rename_files(folder_path)
    AllFilesInFolder = dir(folder_path);
    FilesToRename = AllFilesInFolder(cellfun(@(x) ~x, {AllFilesInFolder.isdir}));
    
    for indx_files = 1:numel(FilesToRename)
        RenamedFile = strrep(FilesToRename(indx_files).name,'PRISMA_TS190922','PRISMA_TS190822');
        RenamedFile = erase(RenamedFile,'PRISMA_TS');
        RenamedFile = erase(RenamedFile,'PRISMA_FF');
        if ~strcmp(RenamedFile,FilesToRename(indx_files).name)
            movefile(fullfile(FilesToRename(indx_files).folder,FilesToRename(indx_files).name),...
                     fullfile(FilesToRename(indx_files).folder,RenamedFile));
        end
    end
end