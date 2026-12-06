function tests = test_style()
% Static checks of every .m file in every folder of
% the library and its tests (the vendored NBT code in
% tests/reference/ is third-party and exempt): the
% GPL-3.0 header and provenance, lines of at most 60
% characters, comments on
% their own line with an empty line before them, and no
% Octave-only syntax.
%
% Copyright (C) 2026 Simon-Shlomo Poil
%
% This program is free software: you can redistribute it
% and/or modify it under the terms of the GNU General
% Public License as published by the Free Software
% Foundation, either version 3 of the License, or (at
% your option) any later version. See LICENSE.

tests = {@headers_carry_licence, ...
  @dfa_header_names_its_nbt_source, ...
  @lines_at_most_60, ...
  @comments_on_own_line_after_blank, ...
  @no_octave_only_syntax};
end

function f = mfiles()
root = fileparts(tests_root());
f = all_mfiles(root);
vendored = {'nbt_doDFA.m', 'nbt_filter_fir.m', ...
  'nbt_GetAmplitudeEnvelope.m'};
for v = 1:numel(vendored)
  keep = cellfun(@(p) isempty(strfind(p, ...
    [filesep 'reference' filesep vendored{v}])), f);
  f = f(keep);
end
assert_true(numel(f) > 5, 'found the .m files');
end

function L = lines_of(file)
txt = fileread(file);
txt = strrep(txt, sprintf('\r'), '');
L = strsplit(txt, sprintf('\n'), ...
  'CollapseDelimiters', false);
if ~isempty(L) && isempty(L{end})
  L(end) = [];
end
end

function [code, cmt] = split_line(s)

% the code and the comment of one line: a % outside a
% single-quoted string starts the comment; a quote after
% a name, a closing bracket, a dot or a quote transposes
code = s;
cmt = '';
instr = false;
prev = ' ';
i = 1;
while i <= numel(s)
  c = s(i);
  if instr
    if c == ''''
      if i < numel(s) && s(i + 1) == ''''
        i = i + 1;
      else
        instr = false;
      end
    end
  elseif c == '%'
    code = s(1:i - 1);
    cmt = s(i:end);
    return
  elseif c == ''''
    if ~(isletter(prev) || any(prev == '0123456789_)]}.'''))
      instr = true;
    end
  end
  if ~isspace(c)
    prev = c;
  end
  i = i + 1;
end
end

function h = header(file)
L = lines_of(file);
h = '';
for i = 1:numel(L)
  s = strtrim(L{i});
  if strncmp(s, 'function', 8) && isempty(h)
    continue
  end
  if isempty(s) || s(1) ~= '%'
    break
  end
  h = [h ' ' s(2:end)];
end
h = regexprep(h, '\s+', ' ');
end

% Require the GPL version notice in each MATLAB source and
% test header.
function headers_carry_licence()
f = mfiles();
for k = 1:numel(f)
  h = header(f{k});
  gpl = 'GNU General Public License';
  ok = ~isempty(strfind(h, gpl)) ...
    && ~isempty(strfind(h, 'version 3'));
  assert_true(ok, ['GPL-3.0 header: ' f{k}]);
end
end

% Require the DFA help to identify the pinned original NBT
% implementation.
function dfa_header_names_its_nbt_source()
h = header(fullfile(fileparts(tests_root()), 'dfa', ...
  'nbt_dfa.m'));
for key = {'nbt_doDFA', '3d5f8eb', 'NBTpublic'}
  assert_true(~isempty(strfind(h, key{1})), ...
    ['nbt_dfa.m header names ' key{1}]);
end
end

% Enforce the repository's 60-character MATLAB source width.
function lines_at_most_60()
f = mfiles();
for k = 1:numel(f)
  L = lines_of(f{k});
  n = cellfun(@numel, L);
  bad = find(n > 60);
  assert_true(isempty(bad), sprintf( ...
    '%s: over 60 characters on line %d', f{k}, ...
    min([bad Inf])));
end
end

% Require standalone comments with consistent spacing.
function comments_on_own_line_after_blank()
f = mfiles();
for k = 1:numel(f)
  L = lines_of(f{k});
  for i = 1:numel(L)
    [code, cmt] = split_line(L{i});
    if isempty(cmt)
      continue
    end
    where = sprintf('%s line %d', f{k}, i);
    assert_true(isempty(strtrim(code)), ...
      ['comment at the end of a code line: ' where]);
    if i == 1
      continue
    end
    p = strtrim(L{i - 1});
    ok = isempty(p) || p(1) == '%' || ...
      strncmp(p, 'function', 8);
    assert_true(ok, ['no empty line before ' where]);
  end
end
end

% Reject syntax specific to Octave in files shared with
% MATLAB.
function no_octave_only_syntax()
pat = {'\<endif\>', '\<endfor\>', '\<endwhile\>', ...
  '\<endfunction\>', '\<end_try_catch\>', ...
  '\<printf\s*\(', '\+=', '-=', '\*=', '!', '#', ...
  '"', '\+\+', '--'};
f = mfiles();
for k = 1:numel(f)
  L = lines_of(f{k});
  for i = 1:numel(L)
    code = split_line(L{i});
    code = regexprep(code, '''[^'']*''', '''''');
    for p = 1:numel(pat)
      hit = regexp(code, pat{p}, 'once');
      assert_true(isempty(hit), sprintf( ...
        '%s line %d: Octave-only %s', f{k}, i, pat{p}));
    end
  end
end
end
