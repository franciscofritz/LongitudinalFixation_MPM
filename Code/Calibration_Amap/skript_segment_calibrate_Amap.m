% This script segments MPM data, removes the biasfield from A maps, and then calibrates A maps

addpath('C:\Users\user\Documents\data\FixationMPMs\matlab')

PMTsat = {
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180420\rtrth_s180420-205249-00001-00224-1_MTsat.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180423\aLR_rtrth_s180423-182741-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180424\aLR_rtrth_s180424-223954-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180425\aLR_rtrth_s180425-204048-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180426\aLR_rtrth_s180426-205806-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180427\aLR_rtrth_s180427-190625-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180429\aLR_rtrth_s180429-213131-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180430\aLR_rtrth_s180430-012200-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180501\aLR_rtrth_s180501-233054-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180502\aLR_rtrth_s180502-214003-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180503\aLR_rtrth_s180503-220134-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180504\aLR_rtrth_s180504-195902-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180507\aLR_rtrth_s180507-210148-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180526\aLR_rtrth_s180526-203526-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180722\aLR_rtrth_s180722-194259-00001-00001-1_MTsat_Warped.nii.gz'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\181016\aLR_rtrth_s181016-222841-00001-00001-1_MTsat_Warped.nii.gz'
    };

PA = {
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180420\rtrth_bf_s180420-205249-00001-00224-1_A.nii    '
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180423\aLR_rtrth_bf_s180423-182741-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180424\aLR_rtrth_bf_s180424-223954-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180425\aLR_rtrth_bf_s180425-204048-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180426\aLR_rtrth_bf_s180426-205806-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180427\aLR_rtrth_bf_s180427-190625-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180429\aLR_rtrth_bf_s180429-213131-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180430\aLR_rtrth_bf_s180430-012200-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180501\aLR_rtrth_bf_s180501-233054-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180502\aLR_rtrth_bf_s180502-214003-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180503\aLR_rtrth_bf_s180503-220134-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180504\aLR_rtrth_bf_s180504-195902-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180507\aLR_rtrth_bf_s180507-210148-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180526\aLR_rtrth_bf_s180526-203526-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\180722\aLR_rtrth_bf_s180722-194259-00001-00001-1_A.nii'
    'C:\Users\user\Documents\data\FixationMPMs\240109_LongReg\181016\aLR_rtrth_bf_s181016-222841-00001-00001-1_A.nii'
    };

for inx = 1:numel(PMTsat)
    % gunzip file
    [p,f,e]=fileparts(PMTsat{inx});
    if inx==1
        Pgunzip = PMTsat{inx};
    else
        Pgunzip = gunzip(PMTsat{inx},p);
    end
    % 
    nrun = 1; % enter the number of runs here
    jobfile = {'C:\Users\user\Documents\data\FixationMPMs\matlab\skript_segment_2channel_job.m'};
    jobs = repmat(jobfile, 1, nrun);
    inputs = cell(2, nrun);
    inputs{1, 1} = Pgunzip; % Segment: Volumes - cfg_files
    inputs{2, 1} = deblank(PA(inx)); % Segment: Volumes - cfg_files
    spm('defaults', 'FMRI');
    spm_jobman('run', jobs, inputs{:});

    [p,f,e] = spm_fileparts(PA{inx});
    mPA     = [p filesep 'm' f e];

    [p,f,e]     = spm_fileparts(Pgunzip);
    c3PMTsat    = [p filesep 'c3' f e];


    calibrate_A(mPA,c3PMTsat);

end

