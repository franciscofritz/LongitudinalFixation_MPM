clear; close all; clc;
% Variable definitions
% Reset random seed for reproducibility
hmri_test_utils.seedRandomNumberGenerator;
dims=[200,500,300];

R1_range=[0.5,6]; % / s
PD_range=[500,2000];
B1_range=[0.4,1.6];
MTsat_range=[0.1,2];

testCase.TestData.R1 = R1_range(1) + diff(R1_range)*rand([dims,1]); % / s
testCase.TestData.PD = PD_range(1) + diff(PD_range)*rand([dims,1]);
testCase.TestData.B1map = B1_range(1) + diff(B1_range)*rand([dims,1]);
testCase.TestData.MTsat = MTsat_range(1) + diff(MTsat_range)*rand([dims,1]);

testCase.TestData.tol = 1e-3*mean(R1_range);

% Sequence params
PDw.TR=25e-3; % s
PDw.fa=deg2rad(6); % rad
T1w.TR=25e-3; % s
T1w.fa=deg2rad(21); % rad
MTw.TR=25e-3; % s
MTw.fa=deg2rad(6); % rad
small_angle_approx=false;

PDw = addDataFields(PDw,testCase.TestData.PD,testCase.TestData.R1,testCase.TestData.B1map);
T1w = addDataFields(T1w,testCase.TestData.PD,testCase.TestData.R1,testCase.TestData.B1map);
MTw = addDataFields_MT(MTw,testCase.TestData.PD,testCase.TestData.R1,testCase.TestData.B1map,testCase.TestData.MTsat/100);

R1est = hmri_calc_R1(PDw,T1w,small_angle_approx);
PDest = hmri_calc_A(PDw,T1w,small_angle_approx);
MTsatEst = hmri_calc_MTsat(MTw,PDest,R1est);

subplot(2,2,1), corrplot([R1est(:),testCase.TestData.R1(:)]);
subplot(2,2,2), corrplot([PDest(:),testCase.TestData.PD(:)]);
subplot(2,2,3), corrplot([MTsatEst(:),testCase.TestData.MTsat(:)]);

function w=addDataFields(w,PD,R1,B1)

w.data=bsxfun(@times,PD,hmri_test_utils.ernst(w.fa*B1,w.TR,R1));
w.B1=B1;

end

function w=addDataFields_MT(w,PD,R1,B1,delta)

w.data=bsxfun(@times,PD,hmri_test_utils.HelmsMTwApprox(w.fa*B1,w.TR,R1,delta));
w.B1=B1;

end
