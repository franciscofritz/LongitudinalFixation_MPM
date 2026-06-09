function RGB_abyss = get_abyss_colormap()

RGB_basic_abyss = [zeros(1,10), 0.9; ...
                   0.0, 0.05, 0.1:0.1:0.9; ...
                   0.0 0.15:0.1:1, 1]';

x = linspace(1,size(RGB_basic_abyss,1),256);
interpolated_abyss = interp1(1:size(RGB_basic_abyss,1),RGB_basic_abyss,x,'linear');

RGB_abyss = fillmissing(interpolated_abyss, 'nearest', 1);

end