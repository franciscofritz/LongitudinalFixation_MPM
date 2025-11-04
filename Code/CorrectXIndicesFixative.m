function xvalues = CorrectXIndicesFixative(table, pfa_points)

% Small code that tells the correct x-axis values given the fixative
% entries per brain.
%Default
%pfa_points indicates if it is 1 or 2 PFA points under study

fixative_types = unique(table.Fixative,'stable');

if pfa_points == 2 && any(contains(fixative_types,"PFA"))
    rep_element = 1+contains(fixative_types,"PFA");
    fixative_types = repelem(fixative_types,rep_element);
    fixative_types{find(strcmp(fixative_types,"PFA"),1,'last')} = 'PFA_Last';
end

xvalues = 2*strcmp(fixative_types,"In-Situ") + ...
          3*strcmp(fixative_types,"PFA") + ...
          4*(pfa_points-1)*strcmp(fixative_types,"PFA_Last") + ...
          (3+pfa_points)*strcmp(fixative_types,"PBS");
% if numel(fixative_types) == 2
%     if ~any(contains(fixative_types,'In-Situ'))
%         xvalues = 3:(3+pfa_points);
%     elseif ~any(contains(fixative_types,'PFA'))
%         xvalues = [2,(3+pfa_points)];
%     else
%         xvalues = 2:(2+pfa_points);
%     end
% end
% 
% if numel(fixative_types) == 1
%     switch fixative_types
%         case 'In-Situ'
%             xvalues = 2;
%         case 'PFA'
%             xvalues = 3;
%         case 'PBS'
%             xvalues = (3 + pfa_points);
%     end
% end

end
