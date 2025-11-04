function out = calibrate_A(PIn,PcCSF)
% Calibration of A maps using CSF TPMs.
% S. Mohammadi 14.11.2024
if ~exist('PIn','var')
    PIn = spm_select(1, '.*_A.nii|img', 'Select A map');
end
VG  = spm_vol(PIn);
if ~exist('PcCSF','var')
    PcCSF      = spm_select(1, '^c.*.nii|img', 'Select CSF tmps');
end
VCSF    = spm_vol(PcCSF);
% if ~exist('Pc12','var')
%     Pc12   = spm_select(1, '^c[12].*.nii|img', 'Select GM and WM tmps');
%     Vc12    = spm_vol(Pc12);
% end
% sz      = size(Vc12,1);
% Ac12    = zeros([VG.dim sz]);
% for inx=1:sz
%     Ac12(:,:,:,inx)    = acid_read_vols(Vc12,VG,1);
% end

% defaults
def.thr     = 0.9;
def.bins    = 50;
def.figs    = true;
def.pos     = [141 171 155];


AIn     = acid_read_vols(VG,VG,1);
ACSF    = acid_read_vols(VCSF,VG,1);

[p_out,f,e] = fileparts(VG.fname);
fname = 'PD';

AMSK        = ( ACSF > def.thr );
const_CSF   = median(AIn(AMSK==1));
if def.figs == true
    f1=figure;
    [x,y] = hist(AIn(find(AMSK==1)),def.bins);
    plot(y,x)
    hold on
    xline(const_CSF)
    if ~exist([p_out filesep 'QA'],'dir')
        mkdir([p_out filesep 'QA'])
    end
    print(f1,'-dpng',fullfile([p_out filesep 'QA'], 'Cohens_d_patient_1.png')); 
    close(f1)
end
Aout        = AIn/const_CSF*100;

acid_write_vol(Aout,VG,p_out,fname,[],[],[],1);
out = const_CSF;
end