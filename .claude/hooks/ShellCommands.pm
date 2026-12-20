package ShellCommands;
# Reads a Bash command line well enough to say which programs it runs and with
# which arguments, so a hook can judge the command and not the text inside it:
# quoted messages, heredoc bodies and comments are never mistaken for commands.
# Shared by check-commit-scope.pl and check-screen-apps.pl.
#
# It errs towards silence. Anything it can't follow (a `case`, an unclosed
# quote, a heredoc with no end) makes walk() return without calling back, and
# the hook then lets the command through.
#
# Perl, not sh, because the job needs a real tokenizer; macOS ships perl, and
# only core modules are used.
use strict;
use warnings;

my $KEYWORD = qr/^(?:if|then|else|elif|do|while|until|!|time|\{|\})$/;

# walk($text, $cwd, $callback): calls back once per program run, in order, with
# an array of words and a context.
#   word:    { t => text, dyn => 1 if part of it is only known at run time }
#   context: { cwd => folder or undef if unknown, vars => {name => value},
#              stdin => heredoc text }
# Follows cd, literal variables, subshells, and bash -c / eval.
sub walk {
    my ($text, $cwd, $cb) = @_;
    _walk($text, { cwd => $cwd, vars => {} }, $cb, 0);
}

sub _walk {
    my ($text, $state, $cb, $depth) = @_;
    return if $depth > 5;
    my $items = parse($text) or return;
    my @saved;
    for my $item (@$items) {
        if ($item->{enter}) { push @saved, { cwd => $state->{cwd}, vars => { %{ $state->{vars} } } }; next }
        if ($item->{leave}) { %$state = %{ pop @saved }; next }
        _run($item, $state, $cb, $depth);
    }
}

sub _run {
    my ($item, $state, $cb, $depth) = @_;
    my @w = map { _expand($_, $state->{vars}) } @{ $item->{words} };
    my %prefix;
    shift @w while @w && !$w[0]{q} && $w[0]{t} =~ $KEYWORD;
    while (@w) {
        if ($w[0]{t} =~ /^([A-Za-z_]\w*)=(.*)$/s) { $prefix{$1} = $w[0]{dyn} ? undef : $2; shift @w; next }
        (my $name = $w[0]{t}) =~ s{.*/}{}s;
        if ($name =~ /^(?:command|exec|builtin|nohup|noglob|env|sudo|nice|caffeinate|stdbuf|g?timeout)$/) {
            shift @w;
            my $takes = { env => 'uS', sudo => 'ugpCh', nice => 'n', caffeinate => 'tw', stdbuf => 'ioe',
                          timeout => 'sk', gtimeout => 'sk', exec => 'a' }->{$name} || '';
            while (@w && $w[0]{t} =~ /^-/) {
                my $o = shift(@w)->{t};
                return if $name eq 'command' && $o =~ /^-[vV]/;    # only looks the program up
                shift @w if $takes ne '' && $o =~ /^-[$takes]$/;
            }
            shift @w if $name =~ /timeout$/;
            next;
        }
        last;
    }
    if (!@w) { $state->{vars}{$_} = $prefix{$_} for keys %prefix; return }
    (my $name = $w[0]{t}) =~ s{.*/}{}s;

    if ($name =~ /^(?:export|declare|typeset|local|readonly)$/) {
        for (@w) { $state->{vars}{$1} = $_->{dyn} ? undef : $2 if $_->{t} =~ /^([A-Za-z_]\w*)=(.*)$/s }
        return;
    }
    if ($name eq 'cd' || $name eq 'pushd') {
        my ($dir) = grep { $_->{t} !~ /^-./ } @w[1 .. $#w];
        $state->{cwd} = $dir ? _resolve($dir, $state->{cwd}) : $name eq 'cd' ? $ENV{HOME} : undef;
        return;
    }
    $state->{cwd} = undef if $name eq 'popd';
    if ($name eq 'eval') { return _walk(join(' ', map { $_->{t} } @w[1 .. $#w]), $state, $cb, $depth + 1) }
    if ($name =~ /^(?:ba|z|da|k|fi)?sh$/) {
        for my $i (1 .. $#w - 1) {
            last if $w[$i]{t} !~ /^-/;
            next if $w[$i]{t} !~ /^-[a-z]*c$/;
            my %inner = (cwd => $state->{cwd}, vars => { %{ $state->{vars} } });
            return _walk($w[ $i + 1 ]{t}, \%inner, $cb, $depth + 1);
        }
    }
    $cb->(\@w, { cwd => $state->{cwd}, vars => { %{ $state->{vars} }, %prefix }, stdin => $item->{stdin} });
}

# Fills in variables the command itself set to a literal value.
sub _expand {
    my ($w, $vars) = @_;
    return $w if !$w->{dyn};
    my %n = %$w;
    my $get = sub { my $v = $vars->{ $_[0] }; $v = $ENV{HOME} if !defined $v && $_[0] eq 'HOME'; $v };
    $n{t} =~ s/(\$\{(\w+)\}|\$([A-Za-z_]\w*))/my $v = $get->(defined $2 ? $2 : $3); defined $v && $v ne '' ? $v : $1/ge;
    $n{dyn} = 0 if $n{t} !~ /[\$<>]/;
    return \%n;
}

sub _resolve {
    my ($w, $cwd) = @_;
    my $d = $w->{t};
    return undef if $w->{dyn} || $d eq '-' || $d =~ /[*?]/;
    $d =~ s/^~(?=\/|$)/$ENV{HOME}/;
    return $d if $d =~ m{^/};
    return defined $cwd ? "$cwd/$d" : undef;
}

# parse($text): the simple commands in order, { words, stdin }, with
# { enter } / { leave } around subshells. undef if the text can't be followed.
sub parse {
    my ($text) = @_;
    my @out;
    pos($text) = 0;
    return eval { _list(\$text, '', \@out, 0); 1 } ? \@out : undef;
}

sub _list {
    my ($r, $end, $out, $depth) = @_;
    die "too deep\n" if $depth > 20;
    my ($w, $redir, @heredocs);
    my $cmd = { words => [], stdin => '' };

    my $end_word = sub {
        return if !defined $w;
        if (defined $redir) {
            push @heredocs, { delim => $w->{t}, strip => $redir eq '<<-', cmd => $cmd } if $redir =~ /^<<-?$/;
            undef $redir;
        }
        else {
            die "case\n" if $w->{t} eq 'case' && !$w->{q} && !grep { $_->{t} !~ $KEYWORD } @{ $cmd->{words} };
            push @{ $cmd->{words} }, $w;
        }
        undef $w;
    };
    my $end_cmd = sub {
        $end_word->();
        push @$out, $cmd if @{ $cmd->{words} };
        $cmd = { words => [], stdin => '' };
    };
    my $add = sub {
        my ($t, %flags) = @_;
        $w ||= { t => '', dyn => 0, q => 0 };
        $w->{t} .= $t;
        $w->{$_} = 1 for keys %flags;
    };
    my $nested = sub {
        push @$out, { enter => 1 };
        _list($r, ')', $out, $depth + 1);
        push @$out, { leave => 1 };
    };
    my $backticks = sub {
        (my $inner = $_[0]) =~ s/\\([`\\\$])/$1/g;
        pos($inner) = 0;
        push @$out, { enter => 1 };
        _list(\$inner, '', $out, $depth + 1);
        push @$out, { leave => 1 };
    };
    # A $ or backtick expansion at the current position, in or out of quotes.
    my $expansion = sub {
        if ($$r =~ /\G\$\(\(.*?\)\)/gcs) { $add->('$(())', dyn => 1) }
        elsif ($$r =~ /\G\$\(/gc) { $nested->(); $add->('$()', dyn => 1) }
        elsif ($$r =~ /\G(\$(\{(?:[^{}]|(?2))*\}))/gc) { $add->($1, dyn => 1) }
        elsif ($$r =~ /\G(\$(?:[A-Za-z_]\w*|[0-9\@*#?\$!-]))/gc) { $add->($1, dyn => 1) }
        elsif ($$r =~ /\G\$/gc) { $add->('$') }
        elsif ($$r =~ /\G`((?:[^`\\]|\\.)*)`/gcs) { $backticks->($1); $add->('$()', dyn => 1) }
        else { return 0 }
        return 1;
    };

    while (1) {
        if ($$r =~ /\G\z/gc) {
            die "unfinished\n" if $end ne '' || @heredocs;
            $end_cmd->();
            die "unfinished heredoc\n" if @heredocs;
            return;
        }
        if ($$r =~ /\G\\\n/gc)  { next }
        if ($$r =~ /\G[ \t\r]+/gc) { $end_word->(); next }
        if ($$r =~ /\G\n/gc) {
            $end_cmd->();
            for my $h (splice @heredocs) {
                while (1) {
                    die "unfinished heredoc\n" if $$r =~ /\G\z/gc;
                    $$r =~ /\G([^\n]*)(?:\n|\z)/gc or die "heredoc\n";
                    my $line = $1;
                    $line =~ s/^\t+// if $h->{strip};
                    last if $line eq $h->{delim};
                    $h->{cmd}{stdin} .= "$line\n";
                }
            }
            next;
        }
        if (!defined $w && $$r =~ /\G#[^\n]*/gc) { next }
        if ($$r =~ /\G[<>]\(/gc) { $nested->(); $add->('<()', dyn => 1); next }
        if ($$r =~ /\G(<<<|<<-|<<|&>>|&>|>>|>\||>&|<&|<>|<|>)/gc) {
            my $op = $1;
            if (defined $w && !$w->{q} && $w->{t} =~ /^\d+$/ && $op !~ /^&/) { undef $w }
            else { $end_word->() }
            $redir = $op;
            next;
        }
        if ($$r =~ /\G(?:&&|\|\||\|&|;;&?|;&|[;&|])/gc) { $end_cmd->(); next }
        if ($$r =~ /\G\(/gc) {
            if (defined $w && $w->{t} =~ /=$/) {    # an array: files=(a b)
                _list($r, ')', [], $depth + 1);
                $add->('()', dyn => 1);
            }
            else { $end_cmd->(); $nested->() }
            next;
        }
        if ($$r =~ /\G\)/gc) {
            die "stray )\n" if $end ne ')';
            $end_cmd->();
            die "unfinished heredoc\n" if @heredocs;
            return;
        }
        if ($$r =~ /\G'([^']*)'/gc) { $add->($1, q => 1); next }
        if ($$r =~ /\G\$'((?:[^'\\]|\\.)*)'/gcs) { $add->($1, q => 1); next }
        if ($$r =~ /\G\$?"/gc) {
            $add->('', q => 1);
            while ($$r !~ /\G"/gc) {
                if    ($$r =~ /\G([^"\\`\$]+)/gc)    { $add->($1) }
                elsif ($$r =~ /\G\\\n/gc)            { }
                elsif ($$r =~ /\G\\(["\\`\$])/gc)    { $add->($1) }
                elsif ($$r =~ /\G\\/gc)              { $add->('\\') }
                elsif (!$expansion->())              { die "unclosed quote\n" }
            }
            next;
        }
        if ($$r =~ /\G\\(.)/gcs) { $add->($1, q => 1); next }
        next if $expansion->();
        if ($$r =~ /\G([^\s\\'"`\$&|;<>()]+)/gc) { $add->($1); next }
        die "can't read on\n";
    }
}

# The hook's side: the Bash command and folder from the hook JSON on stdin, or
# nothing when the text has none of the wanted words (so most calls end here).
sub hook_input {
    my ($wanted) = @_;
    local $/;
    my $raw = <STDIN>;
    return if !defined $raw;
    (my $plain = $raw) =~ s/\\[nrt]/ /g;    # an escaped newline would hide the word after it
    return if $plain !~ $wanted;
    require JSON::PP;
    my $in = eval { JSON::PP::decode_json($raw) } or return;
    my $cmd = ref $in->{tool_input} eq 'HASH' ? $in->{tool_input}{command} : undef;
    return if !defined $cmd || ref $cmd || $cmd !~ $wanted;
    return ($cmd, $in->{cwd});
}

# Prints the decision ("deny" or "ask") with its reason.
sub decide {
    my ($decision, $reason) = @_;
    print JSON::PP->new->ascii->canonical->encode({
        hookSpecificOutput => {
            hookEventName            => 'PreToolUse',
            permissionDecision       => $decision,
            permissionDecisionReason => $reason,
        } }), "\n";
}

1;
