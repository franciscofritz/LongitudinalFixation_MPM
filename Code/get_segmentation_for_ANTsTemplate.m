function get_segmentation_for_ANTsTemplate(str_brain)

dir_timepoints = dir(fullfile(pwd,str_brain,'tmp_preprocessing_folder/250515_ThresholdMPM'));
dir_timepoints = dir_timepoints(~ismember({dir_timepoints.name},{'.','..'}));
nrun = numel(dir_timepoints); % enter the number of runs here
jobfile = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/JobFolder/get_segmentation_for_ANTsTemplate_job.m'};
jobs = repmat(jobfile, 1, nrun);
inputs = cell(5, nrun);
spm('defaults', 'FMRI');

for crun = 1:nrun
    output_dir = fullfile(pwd,str_brain,'tmp_preprocessing_folder/250515_MaskingForANTsTemplate',dir_timepoints(crun).name); 
    if ~exist(output_dir,'dir')
        mkdir(output_dir);
    end

    mtsat_ref = dir(fullfile(dir_timepoints(crun).folder,dir_timepoints(crun).name,'*MTsat.nii'));
    
    inputs{1, crun} = {fullfile(mtsat_ref.folder,mtsat_ref.name)}; % Image Calculator: Input Images - cfg_files
    inputs{2, crun} = ['th_' mtsat_ref.name]; % Image Calculator: Output Filename - cfg_entry
    inputs{3, crun} = {output_dir}; % Image Calculator: Output Directory - cfg_files
    inputs{4, crun} = ['masked_th_' mtsat_ref.name]; % Image Calculator: Output Filename - cfg_entry
    inputs{5, crun} = {output_dir}; % Image Calculator: Output Directory - cfg_files
    disp(['... got inputs from ' dir_timepoints(crun).name ' dataset']);
end

for crun = 1:nrun
   % spm_jobman('run', jobs{crun}, inputs{:,crun});

    if ~strcmp(str_brain,'Brain5') && crun == 1
        continue;
    else
        c1path = dir(fullfile(inputs{5, crun}{1},'c1*nii'));
        c1nii = niftiinfo(fullfile(c1path.folder, c1path.name));
        c1vol = c1nii.MultiplicativeScaling .* ...
            (double(niftiread(c1nii)) + c1nii.AdditiveOffset);

        c2path = dir(fullfile(inputs{5, crun}{1},'c2*nii'));
        c2nii = niftiinfo(fullfile(c2path.folder, c2path.name));
        c2vol = c2nii.MultiplicativeScaling .* ...
            (double(niftiread(c2nii)) + c2nii.AdditiveOffset);

        c3path = dir(fullfile(inputs{5, crun}{1},'c3*nii'));
        c3nii = niftiinfo(fullfile(c3path.folder, c3path.name));        
        c3vol = c3nii.MultiplicativeScaling .* ...
            (double(niftiread(c3nii)) + c3nii.AdditiveOffset);

        brain_mask = (c1vol + c2vol + c3vol) > 0.1;
        CC = bwconncomp(brain_mask,6);
        brain_mask_cleaned = zeros(size(brain_mask));
        numPixels = cellfun(@numel, CC.PixelIdxList);
        [~,idx] = max(numPixels);
        brain_mask_cleaned(CC.PixelIdxList{idx}) = 1;
        
        if ~exist(fullfile(inputs{5,crun}{1},inputs{4,crun}),'file')
            correct_file = dir(fullfile(inputs{5,crun}{1},'tr_th*nii*'));
            mtsat_masked = niftiinfo(fullfile(inputs{5,crun}{1},correct_file.name));
        else
            mtsat_masked = niftiinfo(fullfile(inputs{5,crun}{1},inputs{4,crun}));
        end
        
        mtsat_masked_vol = mtsat_masked.MultiplicativeScaling .* ...
            (double(niftiread(mtsat_masked)) + mtsat_masked.AdditiveOffset);
        cleaned_mtsat = mtsat_masked_vol .* brain_mask_cleaned;
        mtsat_masked.Datatype = 'double';
        mtsat_masked.BitsPerPixel = 64;
        niftiwrite(cleaned_mtsat,fullfile(inputs{5,crun}{1},['cleaned_' inputs{4,crun}]),mtsat_masked,'Compressed',true);    
    end
end

end