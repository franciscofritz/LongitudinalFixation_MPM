function readVolume = reload_volume(path)
    
    niiVolume = niftiinfo(path);
    readVolume = niiVolume.MultiplicativeScaling * ...
             (double(niftiread(niiVolume)) + niiVolume.AdditiveOffset);
end