function tests = test_version()
% The version is stated in one place,
% nbtcore.version(); res.version, CITATION.cff and the
% README's Functions table agree with it. The files are
% parsed as text.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@result_version_from_one_place, ...
  @citation_cff_version_and_fields, ...
  @readme_status_version};
end

function t = repo_text(name)
t = fileread(fullfile(fileparts(tests_root()), name));
end

function v = cff_value(t, key)
m = regexp(t, ['(?m)^' key ':\s*(.*?)\s*$'], ...
  'tokens', 'once');
assert_true(~isempty(m), ['CITATION.cff has ' key]);
v = regexprep(m{1}, '^["'']|["'']$', '');
end

function result_version_from_one_place()
v = nbtcore.version();
assert_true(ischar(v) && ~isempty(regexp(v, ...
  '^\d+\.\d+\.\d+$', 'once')), 'version is x.y.z');
x = 3 + read_f64('white.f64');
r = nbt_dfa(x(1:6000), 100, 'FitRange', [0.5 5], ...
  'CalcRange', [0.1 10]);
assert_true(strcmp(r.version, v), ...
  'res.version equals nbtcore.version()');
end

function citation_cff_version_and_fields()
t = repo_text('CITATION.cff');
assert_true(strcmp(cff_value(t, 'version'), ...
  nbtcore.version()), 'CITATION.cff version');
assert_true(strcmp(cff_value(t, 'cff-version'), ...
  '1.2.0'), 'cff-version 1.2.0');
assert_true(strcmp(cff_value(t, 'title'), ...
  'nbt-algorithms'), 'title nbt-algorithms');
assert_true(~isempty(strfind(t, ...
  '10.3389/fphys.2012.00450')), 'Hardstone doi');
assert_true(isempty(regexp(t, '(?m)^\s*-?\s*email:', ...
  'once')), 'no email key');
assert_true(isempty(regexp(t, ...
  '(?m)^\s*-?\s*repository:', 'once')), ...
  'no repository key');
end

function readme_status_version()
t = repo_text('README.md');
m = regexp(t, ['(?m)^\|\s*`nbt_dfa`\s*\|' ...
  '[^|\n]*\|\s*([^|\n]*?)\s*\|\s*$'], ...
  'tokens', 'once');
assert_true(~isempty(m), 'README row for nbt_dfa');
assert_true(strcmp(m{1}, nbtcore.version()), ...
  'README status equals nbtcore.version()');
end
