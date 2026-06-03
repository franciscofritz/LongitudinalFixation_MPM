clc; clear;

% For simplicity, select the "Nii_for_MPM" folder. It will do a "double
% recursion" to get the folders inside the time-folders.
TimeFolders = uigetdir();

MPMFolders = dir(TimeFolders);
MPMFolders = MPMFolders(cellfun(@(x) x, {MPMFolders.isdir}));
MPMFolders = MPMFolders(cellfun(@(x) (~strcmp('.',x) & ~strcmp('..',x)), {MPMFolders.name}));

for indx_folders = 1:numel(MPMFolders)
    rename_files(fullfile(MPMFolders(indx_folders).folder,MPMFolders(indx_folders).name));
end

function rename_files(folder_path)
    AllFilesInFolder = dir(folder_path);
    FilesToRename = AllFilesInFolder(cellfun(@(x) ~x, {AllFilesInFolder.isdir}));
    
    for indx_files = 1:numel(FilesToRename)
        RenamedFile = strrep(FilesToRename(indx_files).name,'s200303','s200304');
        if ~strcmp(RenamedFile,FilesToRename(indx_files).name)
            movefile(fullfile(FilesToRename(indx_files).folder,FilesToRename(indx_files).name),...
                     fullfile(FilesToRename(indx_files).folder,RenamedFile));
        end
    end
end