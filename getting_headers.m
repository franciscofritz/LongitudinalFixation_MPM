function myheaders = getting_headers(varargin)

mypath      =   'C:\Users\crist\Downloads\20191217_172430_MT_SS_T5_17_MT_SS_T5_17_1_1\20191217_172430_MT_SS_T5_17_MT_SS_T5_17_1_1';
if nargin>0
    mypath  =   varargin{1};
end

cd(mypath);
list        =   dir(mypath);

myheaders   =   struct();
for k=3:length(list)
   if list(k).isdir && ~strcmp(list(k).name,'AdjResult')
           folder   =   list(k).name;
           myheaders(k-2).folder=folder;
       try
           [myheaders(k-2).method, trash]   =   readBrukerParamFile(fullfile(mypath,list(k).name,'method'));
           myheaders(k-2).methodsName       =   myheaders(k-2).method.Method;
       catch
       end
       try       
           [myheaders(k-2).acqp, trash] =   readBrukerParamFile(fullfile(mypath,list(k).name,'acqp')); 
       catch
       end
       try       
           [myheaders(k-2).visu, trash] =   readBrukerParamFile(fullfile(mypath,list(k).name,'visu_pars'));   
       catch
       end
       try       
           [myheaders(k-2).reco, trash] =   readBrukerParamFile(fullfile(mypath,list(k).name,'pdata','1','reco'));
       catch
       end
           
   end
end
fclose all
save('Headers.mat','myheaders');
