function saveNii_from_analysis(Vo11, Vol2, Vol3, Vol4, Vol5, Vol6, Vol7, params)
    Conversion_Name = 'Stueber';
    Ref_values_name = 'Interfield_InVivo';
    DataToConvert = 'InVivo_3T';
    
    % These are the volumes only to show in Figure for the pipeline.
    niftiwrite(params.InSituR1_map,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Ref_values_name '_InSitu_R1.nii']));
    niftiwrite(params.InSituR2s_map,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Ref_values_name '_InSitu_R2s.nii']));

    niftiwrite(params.FixExVivoR1_map,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name '_3TExVivoFixed_R1.nii']));
    niftiwrite(params.FixExVivoR2s_map,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name '_3TExVivoFixed_R2s.nii']));

    niftiwrite(params.FixExVivoR1_7T_map,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name '_7TExVivoFixed_R1.nii']));
    niftiwrite(params.FixExVivoR2s_7T_map,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name  '_7TExVivoFixed_R2s.nii']));
    
    %Changing header to be equal to original image and create also the nii's
    %with only WM.
    Original_Image = niftiinfo(fullfile(params.invivo_path{1},"mean_R1.nii"));
    NiiInfo = niftiinfo(fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name '_7TExVivoFixed_R1.nii']));
    NiiInfo.PixelDimensions = Original_Image.PixelDimensions;
    NiiInfo.Transform = Original_Image.Transform;
    NiiInfo.TransformName = Original_Image.TransformName;
    NiiInfo.raw = Original_Image.raw;
    
    niftiwrite(Vo11,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name  '_MyelinMap_woPipeline.nii']));
    %niftiwrite(Vol2,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name  '_MyelinMap_woFixModel.nii']));
    niftiwrite(Vol3,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name  '_MyelinMap_wPipeline.nii']));
        
    niftiwrite(Vol4,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name '_IronMap_woPipeline.nii']));
    %niftiwrite(Vol5,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name  '_IronMap_woFixModel.nii']));
    niftiwrite(Vol6,fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '_' Ref_values_name  '_IronMap_wPipeline.nii']));
   
    Nii_estimations = dir(fullfile(params.output_results,[datestr(today,"yymmdd") '_' DataToConvert '_' Conversion_Name '*w*.nii']));
    
    for files_indx = 1:numel(Nii_estimations)
        NiiInfo = niftiinfo(fullfile(Nii_estimations(files_indx).folder,Nii_estimations(files_indx).name));
        NiiVol = niftiread(NiiInfo);
        NiiInfo.PixelDimensions = Original_Image.PixelDimensions;
        NiiInfo.Transform = Original_Image.Transform;
        NiiInfo.TransformName = Original_Image.TransformName;
        NiiInfo.raw = Original_Image.raw;
        niftiwrite(NiiVol,fullfile(Nii_estimations(files_indx).folder,Nii_estimations(files_indx).name),NiiInfo);
        NiiVol_Masked = NiiVol .* Vol7;
        MaskedFileName = strsplit(Nii_estimations(files_indx).name,'.');
        niftiwrite(NiiVol_Masked,fullfile(Nii_estimations(files_indx).folder,[MaskedFileName{1} '_WMmasked.nii']),NiiInfo);
    end

end