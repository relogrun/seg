% Read-only Level 3 ASP example for `segd solve --asp examples/knapsack.lp --json`.
% Expects facts like:
%   segd assert item/a cost 3 --tier 1
%   segd assert item/b cost 4 --tier 1
%   segd assert item/c cost 6 --tier 1

% Exclude any item explicitly marked wrong as a candidate.
blocked(E) :- wrong(E, "candidate", "yes", _).

{ pick(E) : fact_int(E, "cost", _, _), not blocked(E) }.
:- #sum { C, E : pick(E), fact_int(E, "cost", C, _) } > 7.
#maximize { C, E : pick(E), fact_int(E, "cost", C, _) }.

#show pick/1.
