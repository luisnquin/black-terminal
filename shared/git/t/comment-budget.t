#!/usr/bin/env perl
use strict;
use warnings;

use Cwd qw(abs_path getcwd);
use File::Basename qw(dirname);
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use Test::More;

my $SCRIPT = abs_path(dirname(__FILE__) . '/../comment-budget.pl');
my $HOME   = tempdir(CLEANUP => 1);
my $CWD    = getcwd();

delete @ENV{grep { /^(?:GIT_|COMMENT_BUDGET|POST_COMMIT_HEAD)/ } keys %ENV};
@ENV{qw(HOME XDG_CONFIG_HOME GIT_CONFIG_NOSYSTEM)} = ($HOME, $HOME, 1);

sub git {
    system('git', '-c', 'user.name=t', '-c', 'user.email=t@example.com', @_) == 0
        or die "git @_ failed\n";
}

sub put {
    my (%files) = @_;
    for my $path (sort keys %files) {
        if (!defined $files{$path}) {
            unlink $path or die "$path: $!\n";
            next;
        }
        make_path(dirname($path));
        open my $fh, '>', $path or die "$path: $!\n";
        print $fh $files{$path};
        close $fh or die "$path: $!\n";
    }
}

sub check {
    my ($mode) = @_;
    my $pid = open(my $fh, '-|') // die "fork: $!\n";
    unless ($pid) {
        open(STDERR, '>&', \*STDOUT) or die "dup: $!\n";
        exec($^X, $SCRIPT, $mode) or die "exec: $!\n";
    }
    local $/;
    my $out = <$fh> // '';
    close $fh;
    return ($? >> 8, $out);
}

sub in_repo {
    my ($before, $after, $body) = @_;
    my $dir = tempdir(CLEANUP => 1);
    chdir $dir or die "$dir: $!\n";
    git('init', '-q');
    put('README.md' => "seed\n", %$before);
    git('add', '--', '.');
    git('commit', '-qm', 'seed');
    put(%$after);
    $body->();
    chdir $CWD or die "$CWD: $!\n";
}

sub staged {
    my ($name, $before, $after, $want_exit, $want_text) = @_;
    in_repo($before, $after, sub {
        git('add', '--', '.');
        my ($exit, $out) = check('pre-commit');
        is($exit, $want_exit, $name) or diag($out);
        like($out, $want_text, "$name: report") if $want_text;
    });
}

sub func {
    my ($n, $note) = @_;
    $note //= "// Reason $n in full words.\n// Second line of reason $n.\n";
    return $note . "export function f$n(a: number) {\n  const b = a * $n;\n  return b + 1;\n}\n\n";
}

sub funcs { return join '', map { func($_) } @_ }

sub bare { return join '', map { func($_, '') } @_ }

staged('nothing staged', {}, {}, 0);
staged('code without comments', {}, {'a.ts' => bare(1 .. 8)}, 0);
staged('new comments within the budget', {}, {'a.ts' => funcs(1, 2)}, 0);
staged('new comments over the budget', {}, {'a.ts' => funcs(1 .. 4)}, 1,
    qr/spent   4 blocks, 8 comment lines/);
staged('a block over the line cap', {}, {'a.ts' => func(1, "// one\n// two\n// three\n")}, 1,
    qr/over block cap/);
staged('comment tokens inside strings', {},
    {'a.ts' => join '', map { "const u$_ = 'see // $_';\n" } 1 .. 8}, 0);
staged('an em dash', {}, {'a.ts' => "// one \xE2\x80\x94 two\nconst a = 1;\n"}, 1,
    qr/em dash in comment/);

staged('rewording in place',
    {'a.ts' => funcs(1 .. 6)},
    {'a.ts' => funcs(1 .. 6) =~ s/Reason/Cause/gr}, 0);
staged('rewording inside the doc blocks of a renamed file',
    {'a.ts' => join '', map { func($_, "/**\n * Reason $_.\n */\n") } 1 .. 8},
    {'a.ts' => undef, 'b.ts' => join '', map { func($_, "/**\n * Cause $_.\n */\n") } 1 .. 8}, 0);
staged('a deletion does not fund new prose in another file',
    {'a.ts' => funcs(1 .. 4)},
    {'a.ts' => bare(1 .. 4), 'b.ts' => funcs(5 .. 8)}, 1,
    qr/spent   4 blocks, 8 comment lines/);

staged('a move into a new file',
    {'a.ts' => funcs(1 .. 8)},
    {'a.ts' => funcs(5 .. 8), 'b.ts' => funcs(1 .. 4)}, 0);
staged('a move into a file that sorts first',
    {'b.ts' => funcs(1 .. 8)},
    {'b.ts' => funcs(5 .. 8), 'a.ts' => funcs(1 .. 4)}, 0);
staged('a move within a file',
    {'a.ts' => funcs(1 .. 12)},
    {'a.ts' => funcs(5 .. 12, 1 .. 4)}, 0);
staged('a move that changes the indentation',
    {'a.ts' => funcs(1 .. 8)},
    {'a.ts' => funcs(5 .. 8), 'b.ts' => funcs(1 .. 4) =~ s/^(?=.)/  /gmr}, 0);
staged('a deleted file split in three',
    {'a.ts' => funcs(1 .. 12)},
    {'a.ts' => undef, 'b.ts' => funcs(1 .. 4), 'c.ts' => funcs(5 .. 8), 'd.ts' => funcs(9 .. 12)}, 0);
staged('a move of doc blocks',
    {'a.ts' => join '', map { func($_, "/**\n * Reason $_.\n */\n") } 1 .. 8},
    {'a.ts' => bare(1 .. 4) . (join '', map { func($_, "/**\n * Reason $_.\n */\n") } 5 .. 8),
     'b.ts' => join '', map { func($_, "/**\n * Reason $_.\n */\n") } 1 .. 4}, 0);
staged('a move of trailing comments',
    {'a.ts' => join '', map { "const c$_ = $_; // unit $_\n" } 1 .. 12},
    {'a.ts' => (join '', map { "const c$_ = $_; // unit $_\n" } 7 .. 12),
     'b.ts' => join '', map { "const c$_ = $_; // unit $_\n" } 1 .. 6}, 0);

staged('a copy is charged',
    {'a.ts' => funcs(1 .. 4)},
    {'b.ts' => bare(9) . funcs(1 .. 4)}, 1, qr/spent   4 blocks, 8 comment lines/);
staged('one deletion pays for one copy',
    {'a.ts' => funcs(1 .. 8)},
    {'a.ts' => funcs(5 .. 8), 'b.ts' => funcs(1 .. 4), 'c.ts' => funcs(1 .. 4)}, 1,
    qr/spent   4 blocks, 8 comment lines/);
staged('only the new comments of a move are charged',
    {'a.ts' => funcs(1 .. 8)},
    {'a.ts' => funcs(5 .. 8), 'b.ts' => funcs(1 .. 4, 11 .. 13)}, 1,
    qr/spent   3 blocks, 6 comment lines/);
staged('a reworded hunk keeps its own credit',
    {'b.ts' => funcs(1 .. 4)},
    {'b.ts' => funcs(1 .. 4) =~ s/Reason/Cause/gr, 'a.ts' => funcs(1, 2)}, 0);

my @SPLIT = ({'a.ts' => funcs(1 .. 8)}, {'a.ts' => funcs(5 .. 8), 'b.ts' => funcs(1 .. 4)});

in_repo(@SPLIT, sub {
    my ($exit, $out) = check('worktree');
    is($exit, 0, 'worktree: a move into an untracked file') or diag($out);
});
in_repo({}, {'a.ts' => funcs(1 .. 4)}, sub {
    my ($exit) = check('worktree');
    is($exit, 2, 'worktree: new comments over the budget');
});

for my $case (['a move stays committed', 'move', @SPLIT],
              ['new comments are reset to the index', 'seed', {}, {'a.ts' => funcs(1 .. 4)}]) {
    my ($name, $subject, $before, $after) = @$case;
    in_repo($before, $after, sub {
        git('add', '--', '.');
        git('commit', '-qm', 'move');
        check('post-commit');
        chomp(my $got = `git log -1 --format=%s`);
        is($got, $subject, "post-commit: $name");
    });
}

in_repo({}, {'a.ts' => funcs(1 .. 4)}, sub {
    git('add', '--', '.');
    local $ENV{COMMENT_BUDGET_EXCLUDE} = 'a.ts';
    my ($exit) = check('pre-commit');
    is($exit, 0, 'an excluded path');
});

done_testing();
