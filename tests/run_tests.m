function run_tests(folder, suites)
% RUN_TESTS  Run every tests/test_*.m and fail closed.
%
% run_tests() runs the tests in this folder and its
% subfolders (tests/common, tests/dfa, ...); run_tests(f)
% those in folder f and its subfolders. run_tests(f, s)
% also errors with nbt:tests:emptySuite when a subfolder
% of f named in the cell s holds no test; with no
% arguments s is common, dfa and envelope. The library is
% put on the path by nbt_setup, and tests/common (the
% shared test helpers) is added. Each test file is a
% function that returns a cell of handles to its local
% test functions.
% One line is printed per test. The call errors with
% nbt:tests:failed when a test fails and with
% nbt:tests:noTests when none is found, so octave-cli
% --eval and matlab -batch exit non-zero.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

here = fileparts(mfilename('fullpath'));
if nargin < 1
  folder = here;
  suites = {'common', 'dfa', 'envelope'};
elseif nargin < 2
  suites = {};
end
old = path();
cleanup = onCleanup(@() path(old));
root = fileparts(here);
addpath(root);
if exist(fullfile(root, 'nbt_setup.m'), 'file')
  nbt_setup();
end
addpath(fullfile(here, 'common'));
files = find_tests(folder);
nrun = 0;
nfail = 0;
counts = zeros(1, numel(files));
for i = 1:numel(files)
  [d, name] = fileparts(files{i});
  before = nrun;
  addpath(d);
  try
    tests = feval(name);
  catch err
    nrun = nrun + 1;
    nfail = nfail + 1;
    fprintf('FAIL %s: %s\n', name, err.message);
    counts(i) = 1;
    continue
  end
  for j = 1:numel(tests)
    tname = [name '/' func2str(tests{j})];
    nrun = nrun + 1;
    try
      tests{j}();
      fprintf('ok   %s\n', tname);
    catch err
      nfail = nfail + 1;
      fprintf('FAIL %s: %s [%s]\n', tname, ...
        err.message, err.identifier);
    end
  end
  counts(i) = nrun - before;
end
fprintf('%d tests, %d failed\n', nrun, nfail);
if nrun == 0
  error('nbt:tests:noTests', 'no tests in %s', folder);
end
if nfail > 0
  error('nbt:tests:failed', '%d of %d tests failed', ...
    nfail, nrun);
end
empty = {};
for k = 1:numel(suites)
  sd = [fullfile(folder, suites{k}) filesep];
  in = strncmp(files, sd, numel(sd));
  if sum(counts(in)) == 0
    empty{end + 1} = suites{k};
  end
end
if ~isempty(empty)
  error('nbt:tests:emptySuite', 'no tests in suite %s', ...
    strjoin(empty, ', '));
end
end

function f = find_tests(d)

% test_*.m in d and, depth first, in its subfolders
f = {};
t = dir(fullfile(d, 'test_*.m'));
for k = 1:numel(t)
  f{end + 1} = fullfile(d, t(k).name);
end
e = dir(d);
for k = 1:numel(e)
  n = e(k).name;
  skip = any(strcmp(n, {'.', '..', 'private', ...
    'fixtures', 'reference'}));
  if e(k).isdir && ~skip && n(1) ~= '.'
    f = [f find_tests(fullfile(d, n))];
  end
end
end
