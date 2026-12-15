function [Full_FolderName,PathSubFolderList] = get_FileandFoldersList(params)

% FJv21(19.02): Small code used to obtain the list of folders from a
% specific path. If required, a list of files/folders can be obtained from
% a specific folder (by params.getsubfolder_list & params.foldername)
% Inputs:
% params: structure variable constaining:
% params.GetSubfolder_List: boolean value (0 or 1) to indicate if a new
% list of folders/files are required from an specific folder's name (see
% next parameter).
% params.FolderName: Name of the folder to get "into" the main list of
% folders and only works if params.getsubfolder_list = 1 (i.e. true).
% Outputs:
% varargout{1}: List of folders from the selected main directory.
% varargout{2}: If params.getsubfolder_list = 1, then it returns the list
% of folders/files in the selected subfolder.
if ~params.onlyfolder
    import javax.swing.JFileChooser; %#ok<SIMPT> 
end

if params.onlyfolder
    if ~isfield(params,'BrainFolderPath')
        pthout = dir(uigetdir(pwd,'Select main directory'));
    else
        pthout = dir(params.BrainFolderPath);
    end
    
    pthout = pthout(cellfun(@(x) x, {pthout.isdir}));
    reduced_pthout = pthout(cellfun(@(x) (~strcmp('.',x) & ~strcmp('..',x)), {pthout.name}));
    Full_FolderName = fullfile({reduced_pthout.folder}',{reduced_pthout.name}');

    if params.GetSubfolder_List
        indx_nii_folder = find(contains(Full_FolderName,params.FolderName), 1, 'last');
        if isempty(indx_nii_folder)
            PathSubFolderList = {};
            return;
        end
        SubFolderList = dir(Full_FolderName{indx_nii_folder});
        SubFolderList = SubFolderList(cellfun(@(x) x, {SubFolderList.isdir}));
        reduced_SubFolderList = SubFolderList(cellfun(@(x) (~strcmp('.',x) & ~strcmp('..',x)), {SubFolderList.name}));
        PathSubFolderList = fullfile({reduced_SubFolderList.folder}',{reduced_SubFolderList.name}');
    end

else % From uigetdir2 function in Matlab Exchange   
    jchooser = javaObjectEDT('javax.swing.JFileChooser', pwd);
    jchooser.setFileSelectionMode(JFileChooser.FILES_AND_DIRECTORIES);
    jchooser.setDialogTitle('Select measurement folders with analysed data');
    jchooser.setMultiSelectionEnabled(true);
    
    status = jchooser.showOpenDialog([]);
    
    if status == JFileChooser.APPROVE_OPTION
        jFile = jchooser.getSelectedFiles();
            pathname{size(jFile,1)} = [];
            for i = 1:size(jFile,1)
                pathname{i} = char(jFile(i).getAbsolutePath);
            end
    elseif status == JFileChooser.CANCEL_OPTION
        pathname = [];
    else
        error('Error occured while picking folders');
    end
    % -FJv21(20.04): If everything is fine, then the pathname variable
    % should contain all the measured folders. So adding the
    % "Analysed_data" should be enough!
    Full_FolderName = pathname';
    PathSubFolderList = fullfile(Full_FolderName,params.FolderName);
end