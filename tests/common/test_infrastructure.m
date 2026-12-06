function tests = test_infrastructure()
% Tests of the test runner, the golden files, the fixtures
% and the library's names.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@runner_fails_on_failing_test, ...
  @runner_fails_on_empty_folder, ...
  @runner_passes_on_passing_tests, ...
  @runner_finds_tests_in_subfolders, ...
  @golden_reproduces_from_vendored_nbt, ...
  @golden_and_fixtures_have_sidecars, ...
  @fixture_signals_have_their_lengths, ...
  @names_vs_old_nbt_case_insensitive};
end

% ---- the runner

function d = scratch(tag)
d = tempname();
mkdir(d);
d = fullfile(d, tag);
mkdir(d);
end

function write_test(d, name, body)
fid = fopen(fullfile(d, [name '.m']), 'w');
fprintf(fid, '%s\n', body{:});
fclose(fid);
end

function id = runner_id(d)
id = '';
try
  evalc('run_tests(d)');
catch err
  id = err.identifier;
end
end

% Verify that a failing test propagates an error from the
% runner.
function runner_fails_on_failing_test()
d = scratch('t1');
write_test(d, 'test_tmpmix1', {
  'function t = test_tmpmix1()'
  't = {@good, @bad};'
  'end'
  'function good()'
  'end'
  'function bad()'
  'error(''x:y'', ''boom'');'
  'end'});
id = runner_id(d);
rmdir(fileparts(d), 's');
assert_true(strcmp(id, 'nbt:tests:failed'), ...
  ['failing test gives ' id]);
end

% Report an empty test folder as an error.
function runner_fails_on_empty_folder()
d = scratch('t2');
id = runner_id(d);
rmdir(fileparts(d), 's');
assert_true(strcmp(id, 'nbt:tests:noTests'), ...
  ['empty folder gives ' id]);
end

% Return successfully for a folder containing only a passing
% test.
function runner_passes_on_passing_tests()
d = scratch('t3');
write_test(d, 'test_tmpok3', {
  'function t = test_tmpok3()'
  't = {@good};'
  'end'
  'function good()'
  'end'});
id = runner_id(d);
rmdir(fileparts(d), 's');
assert_true(isempty(id), ['passing tests give ' id]);
end

% Discover local tests recursively in nested test
% directories.
function runner_finds_tests_in_subfolders()
d = scratch('t4');
mkdir(fullfile(d, 'sub'));
write_test(fullfile(d, 'sub'), 'test_tmpsub4', {
  'function t = test_tmpsub4()'
  't = {@bad};'
  'end'
  'function bad()'
  'error(''x:y'', ''boom'');'
  'end'});
id = runner_id(d);
rmdir(fileparts(d), 's');
assert_true(strcmp(id, 'nbt:tests:failed'), ...
  ['failing test in a subfolder gives ' id]);
end

% ---- golden files and fixtures

% Regenerate the stored reference curves with the vendored
% NBT implementation.
function golden_reproduces_from_vendored_nbt()
g = read_kv(fullfile('golden', 'nbt_doDFA_ac.txt'));
X = [read_f64('signal_a.f64') read_f64('signal_c.f64')];
here = tests_root();
old = path();
addpath(fullfile(here, 'reference'));
try
  r = nbt_golden_dfa(X, g.fs, g.fitinterval, ...
    g.calcinterval);
catch err
  path(old);
  rethrow(err);
end
path(old);
assert_true(isequal(r.windows(:), g.windows(:)), ...
  'windows');
assert_rel(r.F, [g.F_a(:) g.F_c(:)], 1e-12, 'F');
assert_rel(r.alpha, g.alpha, 1e-12, 'alpha');
end

% Check that numeric fixtures and golden outputs have their
% provenance sidecars.
function golden_and_fixtures_have_sidecars()
root = tests_root();
dirs = {'golden', 'fixtures'};
for i = 1:numel(dirs)
  fs = [dir(fullfile(root, dirs{i}, '*.txt')); ...
    dir(fullfile(root, dirs{i}, '*.f64'))];
  assert_true(~isempty(fs), ['files in ' dirs{i}]);
  for k = 1:numel(fs)
    m = fullfile(root, dirs{i}, [fs(k).name '.meta']);
    txt = fileread(m);
    for key = {'generator:', 'date:'}
      assert_true(~isempty(strfind(txt, key{1})), ...
        [fs(k).name ' sidecar ' key{1}]);
    end
    ok = ~isempty(strfind(txt, 'Octave')) || ...
      ~isempty(strfind(txt, 'numpy'));
    assert_true(ok, [fs(k).name ' sidecar versions']);
  end
end
end

% Check the expected number of samples in each bundled
% signal fixture.
function fixture_signals_have_their_lengths()
n = struct('signal_a', 36000, 'signal_b', 36000, ...
  'signal_c', 36000, 'white', 120000, ...
  'bandpassed', 36000, 'envelope', 36000, ...
  'powerlaw_b05', 120000, 'powerlaw_b10', 120000);
k = fieldnames(n);
for i = 1:numel(k)
  x = read_f64([k{i} '.f64']);
  assert_true(numel(x) == n.(k{i}), [k{i} ' length']);
  assert_true(all(isfinite(x)), [k{i} ' finite']);
end
bp = read_f64('bandpassed.f64');
assert_true(abs(mean(bp)) < 1e-6 * std(bp), ...
  'bandpassed has zero mean');
end

% ---- names

% Prevent new names from shadowing legacy NBT on
% case-insensitive filesystems.
function names_vs_old_nbt_case_insensitive()

% macOS file systems ignore case: a name of ours that
% equals an old NBT name up to case shadows it, or is
% shadowed, when both are on the path. We chose
% nbt_dfa, which meets NBT's class nbt_DFA; that one is
% documented here and in the README, and any other file
% of the library (package files included) is an error.
known = {'nbt_dfa'};
root = fileparts(tests_root());
ours = lib_names(root);
low = lower(ours);
assert_true(numel(unique(low)) == numel(low), ...
  'library names unique up to case');
txt = fileread(fullfile(tests_root(), 'reference', ...
  'nbtpublic_names.txt'));
nbt = lower(strtrim(strsplit(strtrim(txt), sprintf('\n'))));
hit = sort(intersect(low, nbt));
assert_true(all(ismember(hit, known)), ...
  ['collisions with old NBT: ' sprintf('%s ', hit{:})]);
readme = fileread(fullfile(root, 'README.md'));
assert_true(~isempty(strfind(readme, 'nbt_DFA')), ...
  'README warns about nbt_DFA');
end

function n = lib_names(root)

% the names of the library, every folder but tests/
n = {};
f = all_mfiles(root);
t = [fullfile(root, 'tests') filesep];
for k = 1:numel(f)
  if ~strncmp(f{k}, t, numel(t))
    [~, n{end + 1}] = fileparts(f{k});
  end
end
end
