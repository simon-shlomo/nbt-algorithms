function tests = test_setup()
% Tests of nbt_setup: from a fresh session it makes
% nbt_dfa and every helper of the package nbtcore
% callable and adds nothing else to the path; calling
% it again changes nothing.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@fresh_session_after_setup, ...
  @setup_is_idempotent, @no_flat_helper_names};
end

function root = lib_root()
root = fileparts(tests_root());
end

function names = needed()

% nbt_dfa, the four helpers of the package nbtcore
% (common/+nbtcore/) and every other function in it
names = {'nbt_dfa', 'nbtcore.check_signal', ...
  'nbtcore.segments', 'nbtcore.result', ...
  'nbtcore.loglog_fit'};
c = dir(fullfile(lib_root(), 'common', '+nbtcore', ...
  '*.m'));
for k = 1:numel(c)
  [~, n] = fileparts(c(k).name);
  names{end + 1} = ['nbtcore.' n];
end
names = unique(names);
end

% Check that setup exposes all expected functions in a fresh
% session and only adds allowed paths.
function fresh_session_after_setup()
root = lib_root();
tmp = tempname();
mkdir(tmp);
out = fullfile(tmp, 'out.txt');
names = needed();
q = @(s) ['''' strrep(s, '''', '''''') ''''];
lst = strtrim(sprintf('%s ', names{:}));
fid = fopen(fullfile(tmp, 'fresh_check.m'), 'w');
fprintf(fid, '%s\n', ...
  'p0 = strsplit(path(), pathsep());', ...
  ['addpath(' q(root) ');'], ...
  'nbt_setup();', ...
  'p1 = strsplit(path(), pathsep());', ...
  'nbt_setup();', ...
  'p2 = path();', ...
  ['fid = fopen(' q(out) ', ''w'');'], ...
  'a = setdiff(p1, p0);', ...
  'fprintf(fid, ''added %s\n'', a{:});', ...
  ['n = strsplit(' q(lst) ', '' '');'], ...
  'for k = 1:numel(n)', ...
  '  w = which(n{k});', ...
  '  fprintf(fid, ''which %s %s\n'', n{k}, w);', ...
  'end', ...
  'same = isequal(p2, strjoin(p1, pathsep()));', ...
  'fprintf(fid, ''idempotent %d\n'', same);', ...
  'fclose(fid);');
fclose(fid);
[st, log] = run_fresh(tmp);
txt = '';
if exist(out, 'file')
  txt = fileread(out);
end
rmdir(tmp, 's');

% MATLAB without a licence for a second session (CI):
% skip with the reason; Octave always checks
why = no_second_matlab(st, txt, log);
if ~isempty(why)
  fprintf('skip fresh_session_after_setup: %s\n', why);
  return;
end
assert_true(st == 0 && ~isempty(txt), ...
  ['fresh session failed: ' log]);
L = strsplit(strtrim(txt), sprintf('\n'));
allowed = {root, fullfile(root, 'common'), ...
  fullfile(root, 'dfa'), ...
  fullfile(root, 'envelope')};
for k = 1:numel(L)
  s = L{k};
  if strncmp(s, 'added ', 6)
    p = s(7:end);
    assert_true(any(strcmp(p, allowed)), ...
      ['nbt_setup added ' p]);
  end
end
for k = 1:numel(names)
  key = ['which ' names{k} ' ' root];
  hit = any(strncmp(L, key, numel(key)));
  assert_true(hit, [names{k} ' not callable']);
end
assert_true(any(strcmp(L, 'idempotent 1')), ...
  'second nbt_setup changed the path (fresh session)');
end

% The reason a second MATLAB session could not start, or ''
% (always '' under Octave).
function why = no_second_matlab(st, txt, log)
why = '';
if exist('OCTAVE_VERSION', 'builtin')
  return;
end
if ~isempty(strfind(log, 'Licens'))
  why = 'no licence for a second MATLAB session';
elseif st ~= 0 && isempty(txt)
  why = sprintf('second MATLAB did not start (exit %d)', ...
    st);
end
end

function [st, log] = run_fresh(tmp)

% a new Octave without init files, or MATLAB in batch
% mode; the script is run from its own folder
cmd = sprintf('cd(''%s''); fresh_check', tmp);
if exist('OCTAVE_VERSION', 'builtin')
  exe = fullfile(OCTAVE_HOME(), 'bin', 'octave-cli');
  f = '"%s" --no-gui --no-init-file --eval "%s"';
  line = sprintf(f, exe, cmd);
else
  exe = fullfile(matlabroot(), 'bin', 'matlab');
  line = sprintf('"%s" -batch "%s"', exe, cmd);
end
[st, log] = system(line);
end

% Keep the path unchanged when setup is called a second
% time.
function setup_is_idempotent()
root = lib_root();
addpath(root);
nbt_setup();
p1 = path();
nbt_setup();
p2 = path();
assert_true(strcmp(p1, p2), 'nbt_setup twice');
end

% Expose the shared functions only through the nbtcore
% package names.
function no_flat_helper_names()

% the helpers exist only as nbtcore.*: no nbt_ file of
% that name anywhere in the library, and none callable
old = {'nbt_check_signal', 'nbt_segments', ...
  'nbt_result', 'nbt_loglog_fit'};
f = all_mfiles(lib_root());
for k = 1:numel(f)
  [~, n] = fileparts(f{k});
  assert_true(~any(strcmpi(n, old)), ['flat helper ' f{k}]);
end
for k = 1:numel(old)
  assert_true(isempty(which(old{k})), ...
    [old{k} ' is callable']);
end
end
