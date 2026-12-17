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
  @runner_fails_on_suite_without_files, ...
  @runner_fails_on_suite_of_empty_cells, ...
  @runner_fails_on_missing_suite, ...
  @runner_passes_when_suites_have_tests, ...
  @runner_without_suites_ignores_empty_dir, ...
  @runner_default_suites_are_the_three, ...
  @golden_reproduces_from_vendored_nbt, ...
  @golden_and_fixtures_have_sidecars, ...
  @fixture_signals_have_their_lengths, ...
  @names_vs_old_nbt_case_insensitive, ...
  @read_kv_makes_valid_field_names};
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

function [id, msg] = runner_suites(d, suites)
id = '';
msg = '';
try
  evalc('run_tests(d, suites)');
catch err
  id = err.identifier;
  msg = err.message;
end
end

function write_ok(d, name)
write_test(d, name, {
  ['function t = ' name '()']
  't = {@good};'
  'end'
  'function good()'
  'end'});
end

% Verify that a named suite without test files makes the
% runner fail with emptySuite, naming the suite.
function runner_fails_on_suite_without_files()
d = scratch('t5');
mkdir(fullfile(d, 'sfull'));
mkdir(fullfile(d, 'semptyq'));
write_ok(fullfile(d, 'sfull'), 'test_tmpok5');
[id, msg] = runner_suites(d, {'sfull', 'semptyq'});
rmdir(fileparts(d), 's');
assert_true(strcmp(id, 'nbt:tests:emptySuite'), ...
  ['suite without files gives ' id]);
assert_true(~isempty(strfind(msg, 'semptyq')), ...
  ['message names the suite: ' msg]);
assert_true(isempty(strfind(msg, 'sfull')), ...
  ['message names only empty suites: ' msg]);
end

% Treat a suite whose test files return no tests as
% empty.
function runner_fails_on_suite_of_empty_cells()
d = scratch('t6');
mkdir(fullfile(d, 'sfull'));
mkdir(fullfile(d, 'snone'));
write_ok(fullfile(d, 'sfull'), 'test_tmpok6');
write_test(fullfile(d, 'snone'), 'test_tmpnone6', {
  'function t = test_tmpnone6()'
  't = {};'
  'end'});
[id, msg] = runner_suites(d, {'sfull', 'snone'});
rmdir(fileparts(d), 's');
assert_true(strcmp(id, 'nbt:tests:emptySuite'), ...
  ['suite of empty cells gives ' id]);
assert_true(~isempty(strfind(msg, 'snone')), ...
  ['message names the suite: ' msg]);
end

% Report a named suite whose folder is missing, and name
% every empty suite.
function runner_fails_on_missing_suite()
d = scratch('t7');
mkdir(fullfile(d, 'sfull'));
write_ok(fullfile(d, 'sfull'), 'test_tmpok7');
s = {'sfull', 'sgoneone', 'sgonetwo'};
[id, msg] = runner_suites(d, s);
rmdir(fileparts(d), 's');
assert_true(strcmp(id, 'nbt:tests:emptySuite'), ...
  ['missing suite gives ' id]);
assert_true(~isempty(strfind(msg, 'sgoneone')), ...
  ['message names the first: ' msg]);
assert_true(~isempty(strfind(msg, 'sgonetwo')), ...
  ['message names the second: ' msg]);
end

% Pass when every named suite has a passing test.
function runner_passes_when_suites_have_tests()
d = scratch('t8');
mkdir(fullfile(d, 'sone'));
mkdir(fullfile(d, 'stwo'));
write_ok(fullfile(d, 'sone'), 'test_tmpok8a');
mkdir(fullfile(d, 'stwo', 'deep'));
write_ok(fullfile(d, 'stwo', 'deep'), 'test_tmpok8b');
id = runner_suites(d, {'sone', 'stwo'});
rmdir(fileparts(d), 's');
assert_true(isempty(id), ['full suites give ' id]);
end

% Keep run_tests(d) free of suite checks, so an empty
% subfolder does not fail it.
function runner_without_suites_ignores_empty_dir()
d = scratch('t9');
mkdir(fullfile(d, 'sfull'));
mkdir(fullfile(d, 'sempty'));
write_ok(fullfile(d, 'sfull'), 'test_tmpok9');
id = runner_id(d);
rmdir(fileparts(d), 's');
assert_true(isempty(id), ['no suites given gives ' id]);
end

% Check that run_tests() requires common, dfa and
% envelope. A text check, because running the whole tree
% from inside a test would recurse into this test.
function runner_default_suites_are_the_three()
txt = fileread(fullfile(tests_root(), 'run_tests.m'));
want = '{''common'', ''dfa'', ''envelope''}';
assert_true(~isempty(strfind(txt, want)), ...
  ['run_tests.m lacks the default ' want]);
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

% Check that read_kv turns every character of a key outside
% [A-Za-z0-9_] into '_', the same in MATLAB and Octave.
function read_kv_makes_valid_field_names()
d = tempname(tests_root());
mkdir(d);
[~, rel] = fileparts(d);
fid = fopen(fullfile(d, 'kv.meta'), 'w');
fprintf(fid, '%s\n', 'crosci source: 1 2', 'a-b.c: 3');
fclose(fid);
try
  s = read_kv(fullfile(rel, 'kv.meta'));
catch err
  rmdir(d, 's');
  rethrow(err);
end
rmdir(d, 's');
assert_true(isfield(s, 'crosci_source'), ...
  'crosci source -> crosci_source');
assert_true(isequal(s.crosci_source, [1 2]), ...
  'crosci_source value');
assert_true(isfield(s, 'a_b_c'), 'a-b.c -> a_b_c');
assert_true(isequal(s.a_b_c, 3), 'a_b_c value');
end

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
