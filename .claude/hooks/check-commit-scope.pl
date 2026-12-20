#!/usr/bin/perl
# PreToolUse hook (Bash): refuses git commands that stage or commit whatever
# is lying around instead of named files. Several sessions can share one
# checkout and one git index, so `git add -A` or a bare `git commit` picks up
# another session's half-done work.
#
# Refused:
#   git add -A, --all, -u with no path; git add . (also :/ * and the like)
#   git commit -a; git commit that names no files, or names only "."
# Let through:
#   git commit <files> -m ..., git commit -m ... -- <files>, and
#     --pathspec-from-file
#   git commit --amend --only (changes just the message) and
#     --allow-empty --only
#   a commit with no files while a merge, cherry-pick, revert or rebase is in
#     progress or started earlier in the same command (git won't take file
#     names then), or after git apply --cached and the like (naming the file
#     would commit all of it)
#   anything on a private index (GIT_INDEX_FILE), or in a repo that the same
#     command just created with git init
#   anything the parser can't follow, or whose arguments are only known when
#     it runs (git commit $ARGS)
#
# Reads the PreToolUse hook JSON on stdin. Tests: ../tests/test-hooks.sh
use strict;
use warnings;
use FindBin;
use lib $FindBin::Bin;
use ShellCommands;

my ($cmd, $cwd) = ShellCommands::hook_input(qr/\bgit\b.*\b(?:add|stage|commit)\b/s) or exit 0;

my $WHY = 'Other sessions may share this checkout and its git index, so this could sweep up their work.';
my ($refusal, $new_repo, $pathless_ok);

ShellCommands::walk($cmd, $cwd, sub {
    my ($w, $ctx) = @_;
    return if $refusal || $w->[0]{t} !~ m{(?:^|/)git$};
    my @a = @$w[1 .. $#$w];
    my @where;    # options that say which repo
    while (@a && $a[0]{t} =~ /^-/) {
        my $o = shift(@a)->{t};
        if ($o =~ /^(?:-C|--git-dir|--work-tree)$/) { push @where, $o, shift @a if @a }
        elsif ($o =~ /^--(?:git-dir|work-tree)=/) { push @where, $o }
        elsif ($o =~ /^(?:-c|--namespace|--exec-path|--super-prefix|--config-env)$/) { shift @a }
    }
    return if !@a || $a[0]{dyn};
    my $sub = shift(@a)->{t};

    if ($sub eq 'init') { $new_repo = 1 }
    if ($sub =~ /^(?:merge|cherry-pick|revert|rebase|pull|am|update-index|read-tree)$/
        || $sub eq 'apply' && grep { $_->{t} =~ /^--(?:cached|index)$/ } @a) { $pathless_ok = 1 }
    return if $new_repo || exists $ctx->{vars}{GIT_INDEX_FILE} || defined $ENV{GIT_INDEX_FILE};

    if    ($sub eq 'add' || $sub eq 'stage') { $refusal = check_add(@a) }
    elsif ($sub eq 'commit')                 { $refusal = check_commit(\@where, $ctx, @a) }
});

ShellCommands::decide('deny', $refusal) if $refusal;
exit 0;

# A path that means "everything here": . ./ .. :/ * ** :(top) :/* and ./*
sub everything {
    my ($p) = @_;
    return !$p->{dyn} && $p->{t} =~ m{^(?::/|:\(top\)|:)?(?:\.{0,2}/)*(?:\.{1,2}|\*{1,2}|)$} && $p->{t} ne '' && $p->{t} !~ m{^/+$};
}

# Leaves out exclusions (:!x, :^x): they name what to skip, not what to take.
sub sweeps {
    my @p = grep { $_->{t} !~ /^:(?:[!^]|\(exclude\))/ } @_;
    return scalar grep { everything($_) } @p;
}

sub check_add {
    my (@paths, $all, $update, $only_paths);
    for (@_) {
        my $t = $_->{t};
        if ($only_paths || $t !~ /^-./) { push @paths, $_; next }
        if ($t eq '--') { $only_paths = 1; next }
        return if $t =~ /^--(?:dry-run|refresh|interactive|patch|edit|help|pathspec-from-file(?:=.*)?)$/;
        return if $t =~ /^-[a-zA-Z]*[nipeh]/;
        $all    = 1 if $t =~ /^--(?:all|no-ignore-removal)$/ || $t =~ /^-[a-zA-Z]*A/;
        $update = 1 if $t eq '--update' || $t =~ /^-[a-zA-Z]*u/;
    }
    my $what = sweeps(@paths) ? 'git add ' . (grep { everything($_) } @paths)[0]{t}
        : @paths   ? return
        : $all    ? 'git add -A'
        : $update ? 'git add -u'
        :           return;
    return "Refused: `$what` stages every change in reach. $WHY Name the files instead: "
        . '`git commit <files> -m "..."` needs no `git add` for files git already tracks (edits and deletions); for new files, '
        . '`git add <new files> && git commit <files> -m "..."`. `git status --short` lists what changed; take only what this task touched.';
}

sub check_commit {
    my ($where, $ctx, @args) = @_;
    my (@paths, %o, $only_paths);
    while (@args) {
        my $a = shift @args;
        my $t = $a->{t};
        if ($only_paths || $t !~ /^-./) { push @paths, $a; next }
        if ($t eq '--') { $only_paths = 1; next }
        if ($t =~ /^--/) {
            return if $t =~ /^--(?:dry-run|short|porcelain|long|help|interactive|patch|pathspec-from-file(?:=.*)?)$/;
            $o{$1} = 1 if $t =~ /^--(all|only|amend)$/;
            shift @args if $t =~ /^--(?:message|file|reuse-message|reedit-message|template|author|date|cleanup|fixup|squash|trailer)$/;
            next;
        }
        my $flags = substr $t, 1;
        while ($flags =~ s/^(.)//s) {
            my $f = $1;
            return if $f eq 'h' || $f eq 'p';
            $o{all}  = 1 if $f eq 'a';
            $o{only} = 1 if $f eq 'o';
            if ($f =~ /[mFCct]/) { shift @args if $flags eq ''; last }
            last if $f =~ /[Su]/;
        }
    }
    my $named = 'Name the files this task touched: `git commit <files> -m "..."` or `git commit -m "..." -- <files>` '
        . '(`git add` new files by name first). Renames and deletions work the same way: name the old and new paths.';

    return "Refused: `git commit -a` commits every changed file. $WHY $named" if $o{all};
    return "Refused: this commits everything under the folder, not named files. $WHY $named" if sweeps(@paths);
    return if @paths || $o{only} || $pathless_ok || in_progress($where, $ctx);
    return "Refused: this amends with everything staged, by any session. $WHY To change only the message: "
        . '`git commit --amend --only -m "..."`. To add files to the commit: `git commit --amend --no-edit -- <files>`.' if $o{amend};
    return "Refused: this commit names no files, so it takes everything staged, by any session. $WHY $named "
        . 'For an empty commit: `git commit --allow-empty --only -m "..."`.';
}

# True while git is part-way through a merge, cherry-pick, revert or rebase,
# and also when the repo can't be found, since then there's no way to tell.
sub in_progress {
    my ($where, $ctx) = @_;
    my $dir = $ctx->{cwd};
    return 1 if !defined $dir || exists $ctx->{vars}{GIT_DIR};
    my @where = map { ref $_ ? $_ : { t => $_ } } @$where;
    return 1 if grep { $_->{dyn} } @where;
    my @args = map { my $t = $_->{t}; $t =~ s/^~(?=\/|$)/$ENV{HOME}/; $t } @where;
    utf8::encode($_) for $dir, @args;
    my $pid = open(my $out, '-|');
    return 1 if !defined $pid;
    if (!$pid) {
        open STDERR, '>', '/dev/null';
        exec 'git', '-C', $dir, @args, 'rev-parse', '--absolute-git-dir' or exit 127;
    }
    my $git = <$out>;
    close $out;
    return 1 if !defined $git;
    chomp $git;
    return scalar grep { -e "$git/$_" } qw(MERGE_HEAD SQUASH_MSG CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply sequencer);
}
