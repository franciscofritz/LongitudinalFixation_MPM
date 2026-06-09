function get_TissueProbabilityMaps_afterLongReg(folder_list,folder_out,params)

if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'get_TPM_BiasCorrectedA_after_antsNonLinReg_job.m'};
end

jobs = repmat(jobfile, 1, numel(folder_list));
inputs = cell(4, numel(folder_list));

avgMT_LongReg = cfg_getfile('FPList',fullfile(folder_out),'LongReg_meanMT.nii'); 

if isempty(avgMT_LongReg)
% This means that the avgMT volume used for segmentation was not created.
    for indx_folder = 1:numel(folder_list)
        if indx_folder == 1
            MTsat_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^rtrth_.*' params.MPM_names{1} '.nii$']); 
            VolRef_data = spm_vol(MTsat_Nii); %It is assumed that it is the same "reference" as for R1.
            Tsum_MT = zeros(VolRef_data{1,1}.dim);
            Tsum_R1 = zeros(VolRef_data{1,1}.dim);
            Tsum_R2s = zeros(VolRef_data{1,1}.dim);
            Tsum_A = zeros(VolRef_data{1,1}.dim);
            continue;       
        end
        
        MTsat_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^aLR_.*' params.MPM_names{1} '.*_Warped.nii.gz$']); 
        R1_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^aLR_.*' params.MPM_names{2} '.nii$']); 
        R2s_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^aLR_.*' params.MPM_names{3} '.nii$']); 
        A_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^aLR_.*' params.MPM_names{4} '.nii$']); 

        Vol_data_MT = spm_vol(MTsat_Nii);
        Vol_data_R2s = spm_vol(R2s_Nii);
        Vol_data_R1 = spm_vol(R1_Nii);
        Vol_data_A = spm_vol(A_Nii);
        
        Image_vol_MT = acid_read_vols(Vol_data_MT{1,1},VolRef_data{1,1},1);
        Image_vol_R2s = acid_read_vols(Vol_data_R2s{1,1},VolRef_data{1,1},1);
        Image_vol_R1 = acid_read_vols(Vol_data_R1{1,1},VolRef_data{1,1},1);
        Image_vol_A = acid_read_vols(Vol_data_A{1,1},VolRef_data{1,1},1);

        Tsum_MT = Tsum_MT + Image_vol_MT;
        Tsum_R1 = Tsum_R1 + Image_vol_R1;
        Tsum_R2s = Tsum_R2s + Image_vol_R2s;
        Tsum_A = Tsum_A + Image_vol_A;
    end

    avgMT = squeeze(Tsum_MT/(numel(folder_list)-1));
    avgR2s = squeeze(Tsum_R2s/(numel(folder_list)-1));
    avgR1 = squeeze(Tsum_R1/(numel(folder_list)-1));
    avgA = squeeze(Tsum_A/(numel(folder_list)-1)); 

    VolRef_data{1,1}.fname = fullfile(folder_out,'LongReg_meanMT.nii');
    VolRef_data{1,1}.descrip = 'Averaged longitudinal-registered MT maps';
    spm_write_vol(VolRef_data{1,1},avgMT);
    VolRef_data{1,1}.fname = fullfile(folder_out,'LongReg_meanR2s.nii');
    VolRef_data{1,1}.descrip = 'Averaged longitudinal-registered R2s maps';
    spm_write_vol(VolRef_data{1,1},avgR2s);
    VolRef_data{1,1}.fname = fullfile(folder_out,'LongReg_meanR1.nii');
    VolRef_data{1,1}.descrip = 'Averaged longitudinal-registered R1 maps';
    spm_write_vol(VolRef_data{1,1},avgR1);
    VolRef_data{1,1}.fname = fullfile(folder_out,'LongReg_meanA.nii');
    VolRef_data{1,1}.descrip = 'Averaged longitudinal-registered A maps';
    spm_write_vol(VolRef_data{1,1},avgA);

    if params.copydata
        copyfile(char(fullfile(folder_out,'*LongReg_mean*')), params.copydata_destination);
    end
end

inputs{1,1} = cfg_getfile('FPList',fullfile(folder_out),'LongReg_meanMT.nii'); % Segment: Volumes - cfg_files
spm('defaults', 'FMRI');
spm_jobman('run', jobs, inputs{:});

if params.copydata
    copyfile(fullfile(folder_out,'*y_LongReg_meanMT.nii'), params.copydata_destination);
end

% Normalisation of the tissue probability masks if *required* (from
% make_new_tpms.m code from Siawoosh)
% From the code, and the way how it must be understand, is that you need to
% add up the different tissue clases and normalised by the sum. If the
% voxel is well normalised, the "sum" across different tissue clases
% should be == 1.

% Load all segments that share "space with the brain":
seg_MT = cfg_getfile('FPList',fullfile(folder_out),['^c.*' '.*_meanMT.*.nii$']); 

for segm_indx = 1:7
    if segm_indx == 1
        Ref_data = seg_MT{1};
        VolRef_data = spm_vol(Ref_data); %It is assumed that it is the same "reference" as for R1.
    end
    seg_data_MT = spm_vol(seg_MT{segm_indx});
    Image_seg_MT(:,:,:,segm_indx) = acid_read_vols(seg_data_MT,VolRef_data,1);
end

for segm_indx = 1:7
    Norm_segm = Image_seg_MT(:,:,:,segm_indx)./sum(Image_seg_MT,4);
    VolRef_data.fname = fullfile(folder_out,['c' num2str(segm_indx) '_Renormalised_LongReg_meanMT.nii']);
    spm_write_vol(VolRef_data,Norm_segm);
    if params.copydata
        copyfile(char(fullfile(folder_out,'c*_Renormalised_*')), params.copydata_destination);
    end
end

end
